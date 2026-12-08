import 'package:flutter/foundation.dart';

import '../../domain/models/control_state.dart';
import '../../domain/models/crop_profile.dart';
import '../../domain/models/sensor_reading.dart';
import '../../domain/models/test_scenario.dart';

/// Contrato do serviço que fala com a estufa (Arduino + Supabase).
///
/// Um *Service* só "embrulha" a fonte de dados externa: não guarda regras
/// de negócio nem decide nada. Quem decide é o Repository.
///
/// Por ser uma classe abstrata, dá para trocar a implementação:
///  * [SimulatedGreenhouseService]: simula sensores e banco (usada agora);
///  * uma futura implementação com `supabase_flutter`, sem mexer em mais nada.
abstract class GreenhouseService {
  /// `true` enquanto a conexão com o banco está funcionando. O simulador
  /// fica sempre `true`; o serviço do Supabase atualiza conforme as
  /// leituras e gravações dão certo ou falham.
  final ValueNotifier<bool> connection = ValueNotifier<bool>(true);

  /// Uma leitura nova a cada segundo.
  Stream<SensorReading> get readings;

  /// Última leitura conhecida (para a tela não nascer vazia).
  SensorReading get currentReading;

  /// Grava na linha da tabela `estufa` o estado dos atuadores e dos modos.
  Future<void> writeState(ControlState state);

  /// Grava na linha da tabela `estufa` os limites do perfil ativo.
  Future<void> writeLimits(CropProfile limits);

  /// Grava na linha da tabela `estufa` os avisos de falha dos sensores
  /// (`falhaSensorSolo` e `falhaSensorTemp`). O padrão não faz nada.
  Future<void> writeFaults({required bool soil, required bool temp}) async {}

  // ----- Modo de testes (só o simulador implementa; os outros ignoram) -----
  // Estes métodos já têm um corpo padrão que não faz nada. Por isso uma
  // implementação real deve usar `extends GreenhouseService` (e não `implements`):
  // assim ela herda os padrões e só sobrescreve o que for diferente.

  /// `true` enquanto as leituras estão "congeladas" nos valores do teste.
  bool get testActive => false;

  /// `true` quando a sonda do solo está simulada como travada.
  bool get soilStuck => false;

  /// `true` quando o sensor de temperatura está simulado como travado.
  bool get tempStuck => false;

  /// Liga ou desliga o modo de testes. Ao ligar, parte das leituras atuais.
  void setTestActive(bool on) {}

  /// Muda as leituras (e os valores de partida) enquanto o teste está ligado.
  void setTestValues(TestValues values) {}

  /// Liga o teste (se preciso) e aplica um cenário pronto.
  void applyScenario(TestScenario scenario) {}

  void dispose();
}
