import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/supabase_config.dart';
import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/sensor_reading.dart';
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
    _start();
  }

  final SupabaseClient _client;
  final _controller = StreamController<SensorReading>.broadcast();
  RealtimeChannel? _channel;
  Timer? _heartbeat;
  Timer? _poll;

  // Valor de partida até chegar a primeira leitura real.
  SensorReading _reading = const SensorReading(
    temperature: 0,
    humidity: 0,
    soilMoisture: 0,
    light: 0,
    waterLevel: 0,
  );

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
              value: SupabaseConfig.rowId,
            ),
            callback: (payload) => _apply(payload.newRecord),
          )
          .subscribe();
    } catch (e) {
      debugPrint('Supabase: Realtime indisponível: $e');
    }
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _fetch());
    _heartbeat = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_controller.isClosed) _controller.add(_reading);
    });
  }

  Future<void> _fetch() async {
    try {
      final row = await _client
          .from(SupabaseConfig.table)
          .select()
          .eq('id', SupabaseConfig.rowId)
          .maybeSingle();
      if (row != null) _apply(row);
    } catch (e) {
      debugPrint('Supabase: erro ao ler: $e');
    }
  }

  double? _num(Map<String, dynamic> row, String key) {
    final v = row[key];
    return v is num ? v.toDouble() : null;
  }

  /// Atualiza a leitura com o que veio na linha. Coluna ausente ou nula
  /// mantém o valor anterior.
  void _apply(Map<String, dynamic> row) {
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
    try {
      await _client
          .from(SupabaseConfig.table)
          .update(values)
          .eq('id', SupabaseConfig.rowId);
    } catch (e) {
      debugPrint('Supabase: erro ao gravar: $e');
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
  }
}
