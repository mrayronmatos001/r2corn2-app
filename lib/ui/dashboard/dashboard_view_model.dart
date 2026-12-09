import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/greenhouse_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/automation_alert.dart';
import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/safety_status.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/use_cases/automation_use_case.dart';
import '../../utils/command.dart';
import '../../utils/result.dart';

/// Dados prontos para desenhar uma bolha de sensor do Painel.
/// (Formatar texto e decidir "fora do limite" é trabalho do ViewModel.)
class BubbleData {
  const BubbleData({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.percent,
    required this.warn,
    this.part,
  });

  final String icon;
  final String label;
  final String value;
  final String unit;

  /// De 3 a 100: quanto do anel fica preenchido.
  final double percent;
  final bool warn;

  /// Peça do modelo 3D que o toque na bolha destaca (pode ser nula).
  final String? part;
}

/// Pílula de sensor mostrada no topo nas outras abas.
class SensorPillData {
  const SensorPillData(this.icon, this.label, this.text, this.warn);
  final String icon;
  final String label;
  final String text;
  final bool warn;
}

class DashboardAlert {
  const DashboardAlert({
    required this.title,
    required this.text,
    this.warning = true,
    this.releaseKey,
    this.releaseLabel,
    this.level,
  });

  final String title;
  final String text;
  final bool warning;

  /// Qual falha o botão limpa (`soil` ou `temp`). Nulo = sem botão.
  final String? releaseKey;
  final String? releaseLabel;
  bool get canRelease => releaseKey != null;

  /// Só no alerta do reservatório: nível de água (0 a 100) para o medidor.
  final double? level;
}

/// ViewModel do Painel: junta leituras, estado dos atuadores e proteções
/// e entrega tudo formatado para a [DashboardView].
class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({
    required GreenhouseRepository greenhouse,
    required ProfileRepository profiles,
    required AutomationUseCase automation,
  })  : _greenhouse = greenhouse,
        _profiles = profiles,
        _automation = automation {
    _reading = greenhouse.latestReading;
    _state = greenhouse.state;
    _profile = profiles.current;
    _safety = automation.safety;

    toggleMode = Command0(_toggleMode);
    togglePump = Command0(_togglePump);
    setWindow = Command1<void, double>((a) => _remember(_greenhouse.setWindowAngle(a)));
    toggleFan = Command0(_toggleFan);
    releasePump = Command0(() async {
      _automation.releasePump();
      return const Ok<void>(null);
    });

    // O ViewModel "ouve" as fontes de dados. Quando algo muda, guarda o
    // novo valor e chama notifyListeners(): a View se reconstrói sozinha.
    _subs = [
      greenhouse.readings.listen((r) {
        _reading = r;
        notifyListeners();
      }),
      greenhouse.stateStream.listen((s) {
        _state = s;
        notifyListeners();
      }),
      profiles.changes.listen((_) {
        _profile = profiles.current;
        notifyListeners();
      }),
      automation.safetyStream.listen((s) {
        _safety = s;
        notifyListeners();
      }),
      automation.alerts.listen(_showTransient),
    ];
  }

  final GreenhouseRepository _greenhouse;
  final ProfileRepository _profiles;
  final AutomationUseCase _automation;
  late final List<StreamSubscription<Object?>> _subs;

  late SensorReading _reading;
  late ControlState _state;
  late CropProfile _profile;
  late SafetyStatus _safety;

  AutomationAlert? _transient;
  Timer? _transientTimer;
  String? message;

  late final Command0<void> toggleMode;
  late final Command0<void> togglePump;
  late final Command1<void, double> setWindow;
  late final Command0<void> toggleFan;
  late final Command0<void> releasePump;

  /// Botão do alerta permanente: `soil` libera a bomba, `temp` limpa a falha do sensor de temperatura.
  void release(String key) {
    if (key == 'temp') {
      _automation.releaseTempSensor();
    } else {
      _automation.releasePump();
    }
  }

  ControlState get state => _state;

  // ----- Sensores -----
  static String _comma(double v, int d) => v.toStringAsFixed(d).replaceAll('.', ',');

  /// Abaixo disso a bolha da bateria fica vermelha.
  static const double batteryWarn = 20;

  /// As bolhas do Painel (mesma ordem da web) + a da bateria.
  List<BubbleData> get bubbles {
    final r = _reading;
    final rate = _state.ecoMode ? 30 : 5;
    double p(double v) => v.clamp(3.0, 100.0).toDouble();
    return [
      BubbleData(
          icon: 'temp', label: 'Temp.', value: _comma(r.temperature, 1), unit: '°C',
          percent: p((r.temperature - 15) / 25 * 100), warn: r.temperature > _profile.tempMax, part: 'dht22'),
      BubbleData(
          icon: 'drop', label: 'Ar', value: r.humidity.round().toString(), unit: '%',
          percent: p(r.humidity), warn: false, part: 'dht22'),
      BubbleData(
          icon: 'leaf', label: 'Solo', value: r.soilMoisture.round().toString(), unit: '%',
          percent: p(r.soilMoisture), warn: r.soilMoisture < _profile.soilMin, part: 'solo'),
      BubbleData(
          icon: 'sun', label: 'Luz', value: r.light.round().toString(), unit: '%',
          percent: p(r.light), warn: false),
      BubbleData(
          icon: 'waves', label: 'Água', value: r.waterLevel.round().toString(), unit: '%',
          percent: p(r.waterLevel), warn: r.waterLevel < AutomationUseCase.reservoirWarn, part: 'nivel'),
      BubbleData(
          icon: 'cpu', label: 'Envio', value: rate.toString(), unit: 's',
          percent: p(rate / 30 * 100), warn: false),
      // Coluna `nivelBateria`; "--" enquanto o Arduino não enviar valor.
      BubbleData(
          icon: 'battery', label: 'Bateria', value: r.batteryLevel?.round().toString() ?? '--', unit: '%',
          percent: p(r.batteryLevel ?? 0), warn: r.batteryLevel != null && r.batteryLevel! < batteryWarn, part: 'baterias'),
    ];
  }

  /// Pílulas de sensor do topo (abas que não são o Painel).
  List<SensorPillData> get sensorPills {
    final r = _reading;
    return [
      SensorPillData('temp', 'Temperatura', '${_comma(r.temperature, 1)} °C', r.temperature > _profile.tempMax),
      SensorPillData('drop', 'Umidade do ar', '${r.humidity.round()} %', false),
      SensorPillData('leaf', 'Umidade do solo', '${r.soilMoisture.round()} %', r.soilMoisture < _profile.soilMin),
      SensorPillData('sun', 'Luminosidade', '${r.light.round()} %', false),
      SensorPillData('waves', 'Nível de água', '${r.waterLevel.round()} %', r.waterLevel < AutomationUseCase.reservoirWarn),
    ];
  }

  String get profileName => _profile.name;

  // ----- Alertas -----
  /// Alertas que ficam na tela enquanto o problema existir.
  List<DashboardAlert> get persistentAlerts => [
        if (_safety.soilSensorFault)
          const DashboardAlert(
            title: 'Possível falha no sensor de solo',
            text: 'A bomba regou ${AutomationUseCase.failCycles} vezes e o solo não subiu. '
                'Bomba bloqueada. Confira a sonda.',
            releaseKey: 'soil',
            releaseLabel: 'Liberar bomba',
          ),
        if (_safety.tempSensorFault)
          const DashboardAlert(
            title: 'Possível falha no sensor de temperatura',
            text: 'Cooler ligado e janela aberta ${AutomationUseCase.failCoolTries} vezes e a temperatura não caiu. '
                'Confira o sensor DHT22.',
            releaseKey: 'temp',
            releaseLabel: 'Sensor verificado',
          ),
        if (_safety.hourlyCapReached)
          DashboardAlert(
            title: 'Limite de água por hora',
            text: 'A bomba já ficou ${_safety.pumpSecondsLastHour} s ligada na última hora. '
                'Libera sozinha em breve.',
          ),
        if (_safety.reservoirLow)
          DashboardAlert(
            title: 'Reservatório baixo',
            text: _reading.waterLevel < AutomationUseCase.reservoirStop
                ? 'Bomba bloqueada até o tanque ser reabastecido.'
                : 'Reabasteça em breve. Abaixo de 15 % a bomba é bloqueada.',
            level: _reading.waterLevel,
          ),
      ];

  /// Aviso que some sozinho depois de alguns segundos.
  DashboardAlert? get transientAlert {
    final t = _transient;
    if (t == null) return null;
    return DashboardAlert(
      title: t.title,
      text: t.text,
      warning: t.severity == AlertSeverity.warning,
    );
  }

  void _showTransient(AutomationAlert alert) {
    _transient = alert;
    _transientTimer?.cancel();
    _transientTimer = Timer(const Duration(seconds: 8), () {
      _transient = null;
      notifyListeners();
    });
    notifyListeners();
  }

  // ----- Ações -----
  Future<Result<void>> _toggleMode() => _remember(_greenhouse.setMode(
        _state.isAutomatic ? OperationMode.manual : OperationMode.automatic,
      ));

  Future<Result<void>> _togglePump() {
    if (_state.isAutomatic) return Future.value(_needManual());
    return _remember(_greenhouse.setPump(!_state.pumpOn));
  }

  Future<Result<void>> _toggleFan() {
    if (_state.isAutomatic) return Future.value(_needManual());
    return _remember(_greenhouse.setFan(!_state.fanOn));
  }

  Result<void> _needManual() {
    const text = 'O modo automático está ativo. Troque para Manual para mexer sozinho.';
    message = text;
    notifyListeners();
    return Failure(Exception(text));
  }

  Future<Result<void>> _remember(Future<Result<void>> future) async {
    final result = await future;
    if (result is Failure<void>) {
      message = result.error.toString();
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
    _transientTimer?.cancel();
    super.dispose();
  }
}
