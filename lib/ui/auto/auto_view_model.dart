import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/greenhouse_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/safety_status.dart';
import '../../domain/use_cases/automation_use_case.dart';
import '../../utils/command.dart';
import '../../utils/result.dart';

/// Descreve um limite ajustável: título, faixa, passo e como ler/gravar
/// o valor dentro de um [CropProfile].
class LimitSpec {
  const LimitSpec({
    required this.title,
    required this.icon,
    required this.leftLabel,
    required this.rightLabel,
    required this.unit,
    required this.min,
    required this.max,
    required this.step,
    required this.read,
    required this.write,
  });

  final String title;
  final String icon;
  final String leftLabel;
  final String rightLabel;
  final String unit;
  final double min;
  final double max;
  final double step;
  final double Function(CropProfile profile) read;
  final CropProfile Function(CropProfile profile, double value) write;

  int get divisions => ((max - min) / step).round();

  String format(double value) {
    final text = step < 1 ? value.toStringAsFixed(1).replaceAll('.', ',') : value.round().toString();
    return '$text $unit';
  }
}

/// Os cinco limites de cada perfil de cultivo.
final List<LimitSpec> limitSpecs = [
  LimitSpec(
    title: 'Umidade mínima do solo',
    icon: 'probe',
    leftLabel: '10 %',
    rightLabel: '90 %',
    unit: '%',
    min: 10,
    max: 90,
    step: 1,
    read: (p) => p.soilMin,
    write: (p, v) => p.copyWith(soilMin: v),
  ),
  LimitSpec(
    title: 'Temperatura máxima',
    icon: 'temp',
    leftLabel: '20 °C',
    rightLabel: '40 °C',
    unit: '°C',
    min: 20,
    max: 40,
    step: 0.5,
    read: (p) => p.tempMax,
    write: (p, v) => p.copyWith(tempMax: v),
  ),
  LimitSpec(
    title: 'Tempo máximo de cada rega',
    icon: 'pump',
    leftLabel: '5 s',
    rightLabel: '60 s',
    unit: 's',
    min: 5,
    max: 60,
    step: 1,
    read: (p) => p.pumpMaxSeconds,
    write: (p, v) => p.copyWith(pumpMaxSeconds: v),
  ),
  LimitSpec(
    title: 'Pausa entre regas',
    icon: 'drop',
    leftLabel: '5 s',
    rightLabel: '2 min',
    unit: 's',
    min: 5,
    max: 120,
    step: 5,
    read: (p) => p.pumpPauseSeconds,
    write: (p, v) => p.copyWith(pumpPauseSeconds: v),
  ),
  LimitSpec(
    title: 'Luz para o modo noturno',
    icon: 'moon',
    leftLabel: '0 %',
    rightLabel: '50 %',
    unit: '%',
    min: 0,
    max: 50,
    step: 1,
    read: (p) => p.nightLight,
    write: (p, v) => p.copyWith(nightLight: v),
  ),
];

class RuleInfo {
  const RuleInfo(this.icon, this.title, this.detail);
  final String icon;
  final String title;
  final String detail;
}

class AutoViewModel extends ChangeNotifier {
  AutoViewModel({
    required GreenhouseRepository greenhouse,
    required ProfileRepository profiles,
    required AutomationUseCase automation,
  })  : _greenhouse = greenhouse,
        _profiles = profiles {
    _state = greenhouse.state;
    _safety = automation.safety;

    setMode = Command1<void, OperationMode>((mode) => _report(_greenhouse.setMode(mode)));
    setEco = Command1<void, bool>((on) => _report(_greenhouse.setEco(on)));
    selectProfile = Command1<void, String>((name) async {
      final result = _profiles.selectProfile(name);
      return _reportSync(result);
    });
    deleteProfile = Command1<void, String>((name) async {
      final result = _profiles.deleteProfile(name);
      return _reportSync(result);
    });

    _subs = [
      greenhouse.stateStream.listen((s) {
        _state = s;
        notifyListeners();
      }),
      profiles.changes.listen((_) => notifyListeners()),
      automation.safetyStream.listen((s) {
        _safety = s;
        notifyListeners();
      }),
    ];
  }

  final GreenhouseRepository _greenhouse;
  final ProfileRepository _profiles;
  late final List<StreamSubscription<Object?>> _subs;
  late ControlState _state;
  late SafetyStatus _safety;

  String? message;

  late final Command1<void, OperationMode> setMode;
  late final Command1<void, bool> setEco;
  late final Command1<void, String> selectProfile;
  late final Command1<void, String> deleteProfile;

  OperationMode get mode => _state.mode;
  bool get ecoMode => _state.ecoMode;
  List<CropProfile> get profiles => _profiles.profiles;
  CropProfile get current => _profiles.current;
  SafetyStatus get safety => _safety;

  /// Muda um limite do perfil em vigor (chamado enquanto o slider se mexe).
  void changeLimit(LimitSpec spec, double value) {
    _profiles.updateLimits(spec.write(_profiles.current, value));
  }

  /// Cria um perfil novo. Devolve `null` se deu certo, ou o texto do erro.
  String? createProfile(CropProfile profile) {
    final result = _profiles.createProfile(profile);
    return result is Failure<void> ? result.error.toString().replaceFirst('Exception: ', '') : null;
  }

  /// Regras de segurança, escritas com os valores do perfil atual.
  List<RuleInfo> get rules {
    final p = current;
    String c1(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
    return [
      RuleInfo('pump', 'Liga a bomba', 'Solo abaixo de ${p.soilMin.round()} %'),
      RuleInfo('pump', 'Desliga a bomba', 'Solo chega a ${(p.soilMin + AutomationUseCase.soilHysteresis).round()} %'),
      RuleInfo('pump', 'Limite de cada rega',
          '${p.pumpMaxSeconds.round()} s ligada, depois pausa de ${p.pumpPauseSeconds.round()} s'),
      RuleInfo('fan', 'Liga o cooler e abre a janela', 'Temperatura acima de ${c1(p.tempMax)} °C'),
      RuleInfo('fan', 'Desliga o cooler e fecha a janela',
          'Temperatura abaixo de ${c1(p.tempMax - AutomationUseCase.tempHysteresis)} °C'),
      const RuleInfo('waves', 'Bloqueia a bomba', 'Reservatório abaixo de 15 %'),
      RuleInfo('probe', 'Falha do sensor de solo',
          '${AutomationUseCase.failCycles} regas seguidas sem o solo subir ${AutomationUseCase.minSoilRise.round()} pontos bloqueiam a bomba'),
      const RuleInfo('pump', 'Limite por hora',
          'No máximo ${AutomationUseCase.hourlyPumpLimit} s de bomba a cada hora'),
      const RuleInfo('fan', 'Tempo mínimo do cooler',
          'Fica ${AutomationUseCase.minFanSeconds} s ligado ou desligado antes de trocar'),
      RuleInfo('moon', 'Modo noturno automático',
          'Luz abaixo de ${p.nightLight.round()} %, liga o modo econômico'),
      RuleInfo('door', 'Trava térmica',
          'No modo econômico, abre a janela acima de ${AutomationUseCase.emergencyTemp.round()} °C'),
    ];
  }

  Future<Result<void>> _report(Future<Result<void>> future) async {
    final result = await future;
    if (result is Failure<void>) {
      message = result.error.toString();
      notifyListeners();
    }
    return result;
  }

  Result<void> _reportSync(Result<void> result) {
    if (result is Failure<void>) {
      message = result.error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
    return result;
  }

  void clearMessage() => message = null;

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    super.dispose();
  }
}
