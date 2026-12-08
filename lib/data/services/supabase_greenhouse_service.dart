import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;

import '../../config/supabase_config.dart';
import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';
import 'greenhouse_service.dart';

/// Serviço real: lê as leituras do Arduino e grava os comandos na linha
/// `estufa` (id = 1) do Supabase.
///
/// `extends` (e não `implements`) para herdar os métodos de teste, que aqui
/// não fazem nada (só o simulador tem modo de testes).
///
/// Como as leituras chegam:
///  1. leitura inicial ao abrir (`select`);
///  2. Realtime: o Supabase avisa na hora quando a linha muda;
///  3. releitura a cada 5 s (plano B, caso o Realtime esteja desligado);
///  4. batimento: a cada 1 s repete a última leitura, porque o resto do app
///     espera uma leitura por segundo (modo automático conta 1 tick/s).
class SupabaseGreenhouseService extends GreenhouseService {
  SupabaseGreenhouseService(this._client) {
    connection.value = false; // só fica "conectado" depois da primeira leitura
    _start();
  }

  final SupabaseClient _client;
  final _controller = StreamController<SensorReading>.broadcast();
  RealtimeChannel? _channel;
  Timer? _heartbeat;
  Timer? _poll;

  // `id` da linha da estufa (um uuid). É descoberto na primeira leitura,
  // porque a tabela tem uma única linha (unidade 001).
  Object? _rowId;
  String? _lastError;

  // Valor de partida até chegar a primeira leitura real.
  SensorReading _reading = const SensorReading(
    temperature: 0,
    humidity: 0,
    soilMoisture: 0,
    light: 0,
    waterLevel: 0,
  );

  // ----- modo de testes -----
  // Enquanto ligado, as leituras do banco são IGNORADAS e valem os valores
  // digitados no app (o Arduino continua gravando no banco, mas o app não
  // olha). Atenção: os comandos (bomba, cooler, janela) continuam sendo
  // gravados no banco de verdade, então o modo automático pode acionar a
  // estufa real com leituras de teste.
  bool _test = false;
  bool _soilStuck = false;
  bool _tempStuck = false;

  @override
  bool get testActive => _test;

  @override
  bool get soilStuck => _soilStuck;

  @override
  bool get tempStuck => _tempStuck;

  @override
  void setTestActive(bool on) {
    _test = on;
    if (!on) {
      _soilStuck = false;
      _tempStuck = false;
      _fetch(); // volta a mostrar a leitura real
    }
  }

  @override
  void setTestValues(TestValues v) {
    _reading = _reading.copyWith(
      temperature: v.temperature,
      humidity: v.humidity,
      soilMoisture: v.soil,
      light: v.light,
      waterLevel: v.level,
    );
    if (!_controller.isClosed) _controller.add(_reading);
  }

  @override
  void applyScenario(TestScenario scenario) {
    _test = true;
    _soilStuck = scenario.soilStuck;
    _tempStuck = scenario.tempStuck;
    setTestValues(scenario.values);
  }

  @override
  Stream<SensorReading> get readings => _controller.stream;

  @override
  SensorReading get currentReading => _reading;

  // ----- nomes das colunas (único lugar a ajustar se mudarem) -----
  static String _col(String camel) {
    if (!SupabaseConfig.snakeCase) return camel;
    return camel.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
  }

  static final _cTemp = _col('temperaturaAtual');
  static final _cHum = _col('umidadeArAtual');
  static final _cSoil = _col('umidadeSoloAtual');
  static final _cLight = _col('luminosidadeAtual');
  static final _cLevel = _col('nivelReservatorio');

  Future<void> _start() async {
    await _fetch();
    _subscribe();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _fetch());
    _heartbeat = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_controller.isClosed) _controller.add(_reading);
    });
  }

  void _subscribe() {
    final id = _rowId;
    if (_channel != null || id == null) return;
    try {
      _channel = _client
          .channel('estufa-linha')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: SupabaseConfig.table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: id,
            ),
            callback: (payload) => _apply(payload.newRecord),
          )
          .subscribe();
    } catch (e) {
      debugPrint('Supabase: Realtime indisponível: $e');
    }
  }

  /// Mostra o erro no log só quando muda (evita encher o terminal).
  void _logError(String what, Object e) {
    final msg = '$what: $e';
    if (msg == _lastError) return;
    _lastError = msg;
    debugPrint('Supabase: $msg');
  }

  Future<void> _fetch() async {
    try {
      // Tabela de uma linha só: pega a primeira.
      final rows = await _client
          .from(SupabaseConfig.table)
          .select()
          .limit(1)
          .timeout(const Duration(seconds: 8));
      if (rows.isEmpty) {
        _logError('erro ao ler', 'a tabela ${SupabaseConfig.table} está vazia ou sem permissão (RLS)');
        return;
      }
      _lastError = null;
      connection.value = true;
      final row = rows.first;
      _rowId ??= row['id'];
      _apply(row);
      _subscribe();
    } catch (e) {
      connection.value = false;
      _logError('erro ao ler', e);
    }
  }

  double? _num(Map<String, dynamic> row, String key) {
    final v = row[key];
    return v is num ? v.toDouble() : null;
  }

  /// Atualiza a leitura com o que veio na linha. Coluna ausente ou nula
  /// mantém o valor anterior.
  void _apply(Map<String, dynamic> row) {
    if (_test) return; // em teste, as leituras do banco não valem
    _reading = _reading.copyWith(
      temperature: _num(row, _cTemp),
      humidity: _num(row, _cHum),
      soilMoisture: _num(row, _cSoil),
      light: _num(row, _cLight),
      waterLevel: _num(row, _cLevel),
    );
    if (!_controller.isClosed) _controller.add(_reading);
  }

  Future<void> _update(Map<String, Object> values) async {
    if (_rowId == null) await _fetch(); // ainda não sabemos o id: tenta ler antes
    final id = _rowId;
    if (id == null) return;
    try {
      await _client
          .from(SupabaseConfig.table)
          .update(values)
          .eq('id', id)
          .timeout(const Duration(seconds: 8));
      connection.value = true;
    } catch (e) {
      connection.value = false;
      _logError('erro ao gravar', e);
    }
  }

  @override
  Future<void> writeState(ControlState state) {
    return _update({
      _col('modoOperacao'): state.isAutomatic ? 'automatico' : 'manual',
      _col('bomba'): state.pumpOn,
      _col('cooler'): state.fanOn,
      _col('anguloJanela'): state.windowAngle.round(),
      _col('irrigacaoRapida'): state.quickIrrigation,
      _col('ventilacaoMaxima'): state.maxVentilation,
      _col('modoEconomico'): state.ecoMode,
    });
  }

  @override
  Future<void> writeFaults({required bool soil, required bool temp}) {
    return _update({
      _col('falhaSensorSolo'): soil,
      _col('falhaSensorTemp'): temp,
    });
  }

  @override
  Future<void> writeLimits(CropProfile limits) {
    return _update({
      _col('limiteUmidadeSoloMin'): limits.soilMin,
      _col('limiteTemperaturaMax'): limits.tempMax,
      _col('tempoMaximoRegaSeg'): limits.pumpMaxSeconds.round(),
      _col('pausaEntreRegasSeg'): limits.pumpPauseSeconds.round(),
      _col('limiteLuminosidadeNoturno'): limits.nightLight.round(),
    });
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _poll?.cancel();
    final ch = _channel;
    if (ch != null) _client.removeChannel(ch);
    _controller.close();
    connection.dispose();
  }
}
