import 'dart:async';
import 'dart:math' as math;

import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';
import 'greenhouse_service.dart';

/// Simula a estufa: sensores que reagem aos atuadores e o "banco".
///
/// A cada segundo, a temperatura e a umidade caminham para um valor-alvo
/// (mais baixo se o cooler está ligado ou a janela aberta), o solo sobe
/// quando a bomba está ligada e seca devagar quando está desligada.
class SimulatedGreenhouseService extends GreenhouseService {
  SimulatedGreenhouseService() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _step());
  }

  final _controller = StreamController<SensorReading>.broadcast();
  late final Timer _timer;
  int _tick = 0;

  SensorReading _reading = const SensorReading(
    temperature: 28.5,
    humidity: 71,
    soilMoisture: 62,
    light: 70,
    waterLevel: 92,
  );

  // Atuadores como o "Arduino" os enxerga (vêm de writeState).
  ControlState _actuators = const ControlState();

  /// Linha da tabela `estufa` simulada em memória (útil para depurar).
  final Map<String, Object> row = {};

  @override
  Stream<SensorReading> get readings => _controller.stream;

  @override
  SensorReading get currentReading => _reading;

  // ----- modo de testes -----
  bool _test = false;
  bool _stuck = false;
  bool _tempStuck = false;
  SensorReading? _base; // valores de partida do teste

  @override
  bool get testActive => _test;

  @override
  bool get soilStuck => _stuck;

  @override
  bool get tempStuck => _tempStuck;

  @override
  void setTestActive(bool on) {
    _test = on;
    if (!on) {
      _stuck = false;
      _tempStuck = false;
    }
    if (on) _base = _reading;
  }

  @override
  void setTestValues(TestValues v) {
    SensorReading change(SensorReading r) => r.copyWith(
          temperature: v.temperature,
          humidity: v.humidity,
          soilMoisture: v.soil,
          light: v.light,
          waterLevel: v.level,
        );
    _reading = change(_reading);
    _base = change(_base ?? _reading);
    _controller.add(_reading);
  }

  @override
  void applyScenario(TestScenario scenario) {
    if (!_test) {
      _test = true;
      _base = _reading;
    }
    _stuck = scenario.soilStuck;
    _tempStuck = scenario.tempStuck;
    setTestValues(scenario.values);
  }

  void _step() {
    _tick++;
    final fan = _actuators.fanOn;
    final open = _actuators.windowOpen;
    final pump = _actuators.pumpOn;

    var temp = _reading.temperature;
    var hum = _reading.humidity;
    var soil = _reading.soilMoisture;
    var level = _reading.waterLevel;
    var light = _reading.light;

    if (!_test) {
      final targetTemp = (fan ? 22.5 : 29.2) - (open ? 0.8 : 0);
      final targetHumidity = (fan ? 64 : 72) - (open ? 6 : 0);
      temp += (targetTemp - temp) * 0.05;
      hum += (targetHumidity - hum) * 0.04;
      light = 68 + 9 * math.sin(_tick / 12);
      if (pump) {
        soil = math.min(85, soil + 1.1);
        level = math.max(5, level - 0.35);
      } else {
        soil = math.max(15, soil - 0.03);
      }
    } else {
      // Em teste, as leituras partem dos valores definidos, mas os atuadores
      // continuam agindo: o cooler esfria e a bomba molha (como na web).
      final b = _base ?? _reading;
      final targetTemp = b.temperature - (fan ? 8 : 0) - (open ? 1 : 0);
      final targetHumidity = math.max(0.0, b.humidity - (fan ? 8 : 0) - (open ? 6 : 0));
      temp += (targetTemp - temp) * 0.06;
      hum += (targetHumidity - hum) * 0.05;
      if (pump) {
        if (!_stuck) soil = math.min(100, soil + 1.1);
        level = math.max(0, level - 0.35);
      }
    }

    if (_tempStuck) temp = _reading.temperature; // sensor travado: a leitura não muda
    _reading = SensorReading(
      temperature: temp,
      humidity: hum,
      soilMoisture: soil,
      light: light,
      waterLevel: level,
    );
    _controller.add(_reading);
  }

  @override
  Future<void> writeState(ControlState state) async {
    _actuators = state;
    row['modoOperacao'] = state.isAutomatic ? 'automatico' : 'manual';
    row['bomba'] = state.pumpOn;
    row['cooler'] = state.fanOn;
    row['anguloJanela'] = state.windowAngle.round();
    row['irrigacaoRapida'] = state.quickIrrigation;
    row['ventilacaoMaxima'] = state.maxVentilation;
    row['modoEconomico'] = state.ecoMode;
  }

  @override
  Future<void> writeLimits(CropProfile limits) async {
    row['limiteUmidadeSoloMin'] = limits.soilMin;
    row['limiteTemperaturaMax'] = limits.tempMax;
    row['tempoMaximoRegaSeg'] = limits.pumpMaxSeconds;
    row['pausaEntreRegasSeg'] = limits.pumpPauseSeconds;
    row['limiteLuminosidadeNoturno'] = limits.nightLight;
  }

  @override
  void dispose() {
    _timer.cancel();
    _controller.close();
  }
}
