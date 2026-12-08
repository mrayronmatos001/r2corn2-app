import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/control_state.dart';
import '../../domain/models/failures.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';
import '../../utils/result.dart';
import '../services/greenhouse_service.dart';

/// Fonte única da verdade (SSOT) para as leituras e para o estado dos
/// atuadores. É o ÚNICO lugar que pode mudar o [ControlState].
///
/// Fluxo unidirecional: a UI chama um método daqui (via ViewModel),
/// o repositório muda o estado, grava no serviço e emite o novo estado
/// pelo [stateStream]; os ViewModels ouvem e a tela se reconstrói.
class GreenhouseRepository {
  GreenhouseRepository({
    required GreenhouseService service,
    ControlState initialState = const ControlState(),
  })  : _service = service,
        _state = initialState,
        _latest = service.currentReading {
    _readingSub = _service.readings.listen((reading) {
      _latest = reading;
      _readings.add(reading);
    });
  }

  /// Abaixo deste nível de água a bomba não pode ser ligada.
  static const double reservoirBlockLevel = 15;

  final GreenhouseService _service;
  final _readings = StreamController<SensorReading>.broadcast();
  final _states = StreamController<ControlState>.broadcast();
  final _tests = StreamController<bool>.broadcast();
  late final StreamSubscription<SensorReading> _readingSub;

  ControlState _state;
  SensorReading _latest;

  // Para lembrar como estavam o cooler e a janela antes da ventilação máxima.
  bool _fanBeforeMaxVent = false;
  double _angleBeforeMaxVent = 0;

  Stream<SensorReading> get readings => _readings.stream;
  SensorReading get latestReading => _latest;

  Stream<ControlState> get stateStream => _states.stream;
  ControlState get state => _state;

  // ---------- modo de testes ----------
  /// `true` quando a conexão com o banco está funcionando.
  ValueListenable<bool> get connection => _service.connection;

  bool get testActive => _service.testActive;
  bool get soilStuck => _service.soilStuck;
  bool get tempStuck => _service.tempStuck;

  /// Avisa quando o modo de testes liga ou desliga.
  Stream<bool> get testStream => _tests.stream;

  void setTestActive(bool on) {
    _service.setTestActive(on);
    _tests.add(_service.testActive);
  }

  void setTestValues(TestValues values) => _service.setTestValues(values);

  void applyScenario(TestScenario scenario) {
    _service.applyScenario(scenario);
    _tests.add(_service.testActive);
  }

  /// Avisa o banco que a falha de um sensor começou ou foi confirmada/resolvida.
  Future<void> writeFaults({required bool soil, required bool temp}) async {
    try {
      await _service.writeFaults(soil: soil, temp: temp);
    } catch (_) {
      // Sem internet: o aviso continua salvo no celular e é enviado na próxima mudança.
    }
  }

  /// Aplica um novo estado inteiro. Usado pelo modo automático.
  Future<Result<void>> update(ControlState next) => _apply(next);

  Future<Result<void>> setMode(OperationMode mode) =>
      _apply(_state.copyWith(mode: mode));

  Future<Result<void>> setPump(bool on) {
    if (on && _latest.waterLevel < reservoirBlockLevel) {
      return Future.value(const Failure(ReservoirLowException()));
    }
    return _apply(_state.copyWith(
      pumpOn: on,
      // Desligar a bomba também encerra a irrigação rápida.
      quickIrrigation: on ? _state.quickIrrigation : false,
    ));
  }

  Future<Result<void>> setFan(bool on) => _apply(_state.copyWith(fanOn: on));

  /// O slider da janela manda muitos valores seguidos. Por isso aqui NÃO
  /// esperamos a gravação terminar: o estado local muda na hora e a gravação
  /// segue em segundo plano (só o último valor importa). Se esperássemos, o
  /// `Command` ficaria "ocupado" durante a gravação na internet e ignoraria
  /// o valor final do slider, que então voltaria para um ângulo antigo.
  Future<Result<void>> setWindowAngle(double angle) =>
      _apply(_state.copyWith(windowAngle: angle.clamp(0, 180).toDouble()), wait: false);

  Future<Result<void>> setEco(bool on) {
    // No modo econômico a janela fica fechada (a não ser na ventilação máxima).
    final closeWindow = on && !_state.maxVentilation;
    return _apply(_state.copyWith(
      ecoMode: on,
      windowAngle: closeWindow ? 0 : _state.windowAngle,
    ));
  }

  /// Irrigação rápida: liga a bomba por alguns segundos.
  /// Quem desliga depois é o modo automático (caso de uso), que conta o tempo.
  Future<Result<void>> startQuickIrrigation() {
    if (_latest.waterLevel < reservoirBlockLevel) {
      return Future.value(const Failure(ReservoirLowException()));
    }
    return _apply(_state.copyWith(quickIrrigation: true, pumpOn: true));
  }

  Future<Result<void>> setMaxVentilation(bool on) {
    if (on && !_state.maxVentilation) {
      _fanBeforeMaxVent = _state.fanOn;
      _angleBeforeMaxVent = _state.windowAngle;
      return _apply(_state.copyWith(
        maxVentilation: true,
        fanOn: true,
        windowAngle: 180,
      ));
    }
    if (!on && _state.maxVentilation) {
      return _apply(_state.copyWith(
        maxVentilation: false,
        fanOn: _fanBeforeMaxVent,
        windowAngle: _state.ecoMode ? 0 : _angleBeforeMaxVent,
      ));
    }
    return Future.value(const Ok<void>(null));
  }

  Future<Result<void>> _apply(ControlState next, {bool wait = true}) async {
    // 1) Atualiza a verdade local e avisa quem está ouvindo.
    _state = next;
    _states.add(next);
    // 2) Grava no "banco" (serviço), uma gravação por vez e sempre na ordem.
    final done = _enqueueWrite();
    if (!wait) {
      done.catchError((Object _) {}); // erro de gravação em segundo plano: ignora
      return const Ok<void>(null);
    }
    try {
      await done;
      return const Ok<void>(null);
    } catch (e) {
      return Failure(WriteFailedException('Não foi possível gravar: $e'));
    }
  }

  // ----- fila de gravação -----
  // Com a internet, cada gravação demora. Se duas rodassem ao mesmo tempo,
  // a mais antiga poderia chegar por último e desfazer a mais nova. Então:
  // uma por vez, e se chegarem várias enquanto uma roda, só a última é enviada.
  bool _writing = false;
  bool _dirty = false;
  final _waiters = <Completer<void>>[];

  Future<void> _enqueueWrite() {
    final completer = Completer<void>();
    _waiters.add(completer);
    _dirty = true;
    if (!_writing) _flush();
    return completer.future;
  }

  Future<void> _flush() async {
    _writing = true;
    try {
      while (_dirty) {
        _dirty = false;
        final batch = List<Completer<void>>.of(_waiters);
        _waiters.clear();
        Object? error;
        try {
          await _service.writeState(_state);
        } catch (e) {
          error = e;
        }
        for (final c in batch) {
          if (error == null) {
            c.complete();
          } else {
            c.completeError(error);
          }
        }
      }
    } finally {
      _writing = false;
    }
  }

  void dispose() {
    _readingSub.cancel();
    _readings.close();
    _states.close();
    _tests.close();
  }
}
