import 'dart:async';
import 'dart:collection';

import '../../data/repositories/greenhouse_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../models/automation_alert.dart';
import '../models/control_state.dart';
import '../models/crop_profile.dart';
import '../models/safety_status.dart';
import '../models/sensor_reading.dart';

/// Regras do modo automático (a "Logic Layer" da arquitetura).
///
/// Por que isto é um caso de uso e não fica no ViewModel? Porque a lógica
/// é grande, não depende de nenhuma tela e precisa rodar o tempo todo,
/// mesmo com o app em outra aba. Aqui ela fica isolada e testável.
///
/// A cada leitura nova (1 por segundo) o método [tick] é chamado. Ele lê o
/// estado atual no repositório, decide o que fazer e, se algo mudou,
/// devolve o novo estado ao repositório.
///
/// Essas mesmas regras precisam existir no código do Arduino: é ele que
/// protege a estufa de verdade quando o celular está desligado.
class AutomationUseCase {
  AutomationUseCase({
    required GreenhouseRepository greenhouse,
    required ProfileRepository profiles,
    bool initialSoilFault = false,
    void Function(bool fault)? onSoilFaultChanged,
    bool initialTempFault = false,
    void Function(bool fault)? onTempFaultChanged,
  })  : _greenhouse = greenhouse,
        _profiles = profiles,
        _soilFault = initialSoilFault,
        _onSoilFaultChanged = onSoilFaultChanged,
        _tempFault = initialTempFault,
        _onTempFaultChanged = onTempFaultChanged;

  // ----- constantes das regras -----
  static const double soilHysteresis = 5; // desliga a bomba 5 pontos acima do limite
  static const double tempHysteresis = 1.5; // desliga o cooler 1,5 °C abaixo do limite
  static const double ecoSoilOffset = 15; // no modo econômico o limite do solo cai 15
  static const double emergencyTemp = 35; // trava térmica (°C)
  static const double reservoirStop = 15; // abaixo disso a bomba para
  static const double reservoirWarn = 25; // abaixo disso aparece o alerta
  static const int minFanSeconds = 20; // tempo mínimo do cooler em cada estado
  static const int failCycles = 3; // regas seguidas sem efeito = sensor com falha
  static const double minSoilRise = 5; // quanto o solo deve subir numa rega
  static const int hourlyPumpLimit = 180; // segundos de bomba por hora
  static const int quickSeconds = 6; // duração da irrigação rápida
  static const int coolCheckSeconds = 20; // cada tentativa de resfriar dura 20 s
  static const int failCoolTries = 3; // tentativas seguidas sem a temperatura cair = sensor com falha
  static const double minTempDrop = 0.5; // quanto a temperatura deve cair numa tentativa (°C)

  final GreenhouseRepository _greenhouse;
  final ProfileRepository _profiles;

  final _alerts = StreamController<AutomationAlert>.broadcast();
  final _safetyController = StreamController<SafetyStatus>.broadcast();
  StreamSubscription<SensorReading>? _sub;

  // ----- memória das regras (muda a cada segundo) -----
  int _tickCount = 0;
  final Queue<int> _pumpHistory = Queue<int>(); // segundos em que a bomba estava ligada
  int _pumpSeconds = 0; // há quantos segundos a rega atual começou
  int _pauseLeft = 0; // pausa restante entre regas
  int _failedCycles = 0;
  double _soilAtStart = 0;
  bool _soilFault; // vem salvo do aparelho: só sai quando o usuário confirma
  final void Function(bool fault)? _onSoilFaultChanged;
  bool _tempFault; // também salvo no aparelho
  final void Function(bool fault)? _onTempFaultChanged;
  int _coolSeconds = 0; // há quantos segundos o cooler está ligado com a janela aberta
  double _coolStartTemp = 0;
  int _failedCool = 0;
  int _lastFanChange = -1000;
  bool _emergency = false;
  bool _nightAuto = false; // modo econômico ligado por falta de luz
  bool _nightMute = false; // usuário desligou o econômico no escuro
  int _quickLeft = 0;
  OperationMode? _prevMode;
  bool _prevEco = false;

  SafetyStatus _safety = const SafetyStatus();

  /// Avisos temporários (bomba pausada, trava térmica, modo noturno...).
  Stream<AutomationAlert> get alerts => _alerts.stream;

  /// Situação das proteções. Emite só quando muda.
  Stream<SafetyStatus> get safetyStream => _safetyController.stream;
  SafetyStatus get safety => _safety;

  /// Começa a ouvir as leituras do repositório.
  void start() {
    _sub ??= _greenhouse.readings.listen(tick);
  }

  /// Botão "Liberar bomba": o usuário conferiu a sonda de solo.
  void releasePump() {
    if (_soilFault) _onSoilFaultChanged?.call(false);
    _soilFault = false;
    _failedCycles = 0;
    _emitSafety(_greenhouse.latestReading);
  }

  /// Botão "Sensor verificado" da temperatura: a pessoa conferiu ou trocou o sensor.
  void releaseTempSensor() {
    if (_tempFault) _onTempFaultChanged?.call(false);
    _tempFault = false;
    _failedCool = 0;
    _coolSeconds = 0;
    _emitSafety(_greenhouse.latestReading);
  }

  /// Processa 1 segundo de funcionamento. Público para poder ser testado.
  void tick(SensorReading r) {
    _tickCount++;
    var s = _greenhouse.state;
    final before = s;
    final p = _profiles.current;
    final auto = s.isAutomatic;

    // --- anotações do segundo ---
    if (s.pumpOn) _pumpHistory.add(_tickCount);
    while (_pumpHistory.isNotEmpty && _pumpHistory.first < _tickCount - 3600) {
      _pumpHistory.removeFirst();
    }

    // O usuário passou para automático: começa sem pausa pendente.
    if (_prevMode != OperationMode.automatic && auto) _pauseLeft = 0;
    // O usuário desligou o modo econômico no escuro: respeita a escolha.
    if (_prevEco && !s.ecoMode && r.light < p.nightLight + 5) {
      _nightMute = true;
      _nightAuto = false;
    }

    // --- irrigação rápida: desliga sozinha depois de alguns segundos ---
    if (s.quickIrrigation) {
      if (_quickLeft == 0) _quickLeft = quickSeconds;
      _quickLeft--;
      if (_quickLeft <= 0) {
        s = s.copyWith(quickIrrigation: false, pumpOn: false);
        _quickLeft = 0;
      }
    } else {
      _quickLeft = 0;
    }

    if (auto) s = _automaticRules(r, s, p);

    // --- proteção do reservatório vale em qualquer modo ---
    if (s.pumpOn && r.waterLevel < reservoirStop) {
      s = s.copyWith(pumpOn: false, quickIrrigation: false);
      _alert('Bomba bloqueada',
          'Reservatório quase vazio. Reponha a água para voltar a irrigar.',
          warn: true);
    }

    _checkTempSensor(r, s, p);

    _prevMode = s.mode;
    _prevEco = s.ecoMode;
    if (s != before) _greenhouse.update(s);
    _emitSafety(r);
  }

  /// Cooler ligado + janela aberta deveria esfriar. Se, em 3 tentativas de 20 s
  /// (seguidas, em qualquer modo), a temperatura não cair 0,5 °C estando acima do
  /// limite, o sensor de temperatura provavelmente está com defeito.
  void _checkTempSensor(SensorReading r, ControlState s, CropProfile p) {
    final cooling = s.fanOn && s.windowAngle >= 90;
    if (!cooling) {
      _coolSeconds = 0;
      return;
    }
    if (_coolSeconds == 0) _coolStartTemp = r.temperature;
    _coolSeconds++;
    if (_coolSeconds < coolCheckSeconds) return;
    _coolSeconds = 0; // fim de uma tentativa; a próxima começa já
    final hot = _coolStartTemp > p.tempMax;
    final dropped = _coolStartTemp - r.temperature >= minTempDrop;
    if (dropped) {
      _failedCool = 0;
    } else if (hot) {
      _failedCool++;
      if (_failedCool >= failCoolTries && !_tempFault) {
        _tempFault = true;
        _onTempFaultChanged?.call(true);
        _alert('Possível falha no sensor de temperatura',
            'Cooler ligado e janela aberta $failCoolTries vezes e a temperatura não caiu. Confira o sensor DHT22.',
            warn: true);
      }
    }
  }

  ControlState _automaticRules(SensorReading r, ControlState start, CropProfile p) {
    var s = start;
    final low = r.waterLevel < reservoirStop;

    // ===== modo noturno automático =====
    if (!s.ecoMode && !_nightMute && r.light < p.nightLight) {
      s = s.copyWith(
        ecoMode: true,
        windowAngle: s.maxVentilation ? s.windowAngle : 0,
      );
      _nightAuto = true;
      _alert('Modo noturno',
          'Pouca luz (${r.light.round()} %). O modo econômico foi ligado.');
    } else if (r.light >= p.nightLight + 5) {
      if (_nightAuto && s.ecoMode) {
        s = s.copyWith(ecoMode: false);
        _alert('Dia de novo', 'A luz voltou. O modo econômico foi desligado.');
      }
      _nightAuto = false;
      _nightMute = false;
    }

    // ===== bomba =====
    if (!s.quickIrrigation) {
      final threshold = s.ecoMode ? p.soilMin - ecoSoilOffset : p.soilMin;
      if (s.pumpOn) {
        _pumpSeconds++;
        if (low) {
          s = s.copyWith(pumpOn: false);
          _alert('Bomba bloqueada',
              'Reservatório quase vazio. Reponha a água para voltar a irrigar.',
              warn: true);
        } else if (r.soilMoisture >= threshold + soilHysteresis) {
          // Chegou na umidade desejada (com histerese): terminou a rega.
          s = s.copyWith(pumpOn: false);
          _failedCycles = 0;
        } else if (_pumpSeconds >= p.pumpMaxSeconds) {
          // Tempo máximo da rega: desliga e espera a pausa.
          s = s.copyWith(pumpOn: false);
          _pauseLeft = p.pumpPauseSeconds.round();
          if (r.soilMoisture < _soilAtStart + minSoilRise) {
            _failedCycles++;
          } else {
            _failedCycles = 0;
          }
          if (_failedCycles >= failCycles) {
            _soilFault = true;
            _onSoilFaultChanged?.call(true);
            _alert('Possível falha no sensor de solo',
                'O solo não subiu depois de $failCycles regas. A bomba fica bloqueada até você verificar ou trocar o sensor.',
                warn: true);
          } else {
            _alert('Bomba pausada',
                'Ficou ${p.pumpMaxSeconds.round()} s ligada. '
                    'Volta a irrigar em ${p.pumpPauseSeconds.round()} s.');
          }
        }
      } else {
        if (_pauseLeft > 0) {
          _pauseLeft--;
        } else if (r.soilMoisture < threshold &&
            !low &&
            !_soilFault &&
            _pumpHistory.length < hourlyPumpLimit) {
          s = s.copyWith(pumpOn: true);
          _pumpSeconds = 0;
          _soilAtStart = r.soilMoisture;
        }
      }
    }

    // ===== trava térmica (só no modo econômico) =====
    if (!s.maxVentilation) {
      if (!s.ecoMode) {
        _emergency = false;
      } else if (!_emergency && r.temperature > emergencyTemp) {
        _emergency = true;
        s = s.copyWith(fanOn: true, windowAngle: 180);
        _lastFanChange = _tickCount;
        _alert('Trava térmica',
            'Passou de ${emergencyTemp.round()} °C. A janela abriu mesmo no modo econômico.',
            warn: true);
      } else if (_emergency && r.temperature <= emergencyTemp - tempHysteresis) {
        _emergency = false;
        s = s.copyWith(fanOn: false, windowAngle: 0);
      }
    }

    // ===== cooler e janela (regra normal) =====
    if (!s.maxVentilation && !_emergency) {
      final canChange = _tickCount - _lastFanChange >= minFanSeconds;
      if (!s.fanOn && r.temperature > p.tempMax && canChange) {
        s = s.copyWith(fanOn: true, windowAngle: s.ecoMode ? s.windowAngle : 180);
        _lastFanChange = _tickCount;
      } else if (s.fanOn &&
          r.temperature <= p.tempMax - tempHysteresis &&
          canChange) {
        s = s.copyWith(fanOn: false, windowAngle: s.ecoMode ? s.windowAngle : 0);
        _lastFanChange = _tickCount;
      }
    }
    return s;
  }

  void _alert(String title, String text, {bool warn = false}) {
    _alerts.add(AutomationAlert(
      title: title,
      text: text,
      severity: warn ? AlertSeverity.warning : AlertSeverity.info,
    ));
  }

  void _emitSafety(SensorReading r) {
    final next = SafetyStatus(
      soilSensorFault: _soilFault,
      tempSensorFault: _tempFault,
      hourlyCapReached: _pumpHistory.length >= hourlyPumpLimit,
      pumpSecondsLastHour: _pumpHistory.length,
      reservoirLow: r.waterLevel < reservoirWarn,
      thermalEmergency: _emergency,
      nightModeAuto: _nightAuto,
      pauseSecondsLeft: _pauseLeft,
    );
    if (next != _safety) {
      _safety = next;
      _safetyController.add(next);
    }
  }

  void dispose() {
    _sub?.cancel();
    _alerts.close();
    _safetyController.close();
  }
}
