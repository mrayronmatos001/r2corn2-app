import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;
import 'package:provider/single_child_widget.dart';

import '../data/repositories/greenhouse_repository.dart';
import '../data/repositories/profile_repository.dart';
import '../data/services/greenhouse_service.dart';
import '../data/services/local_storage.dart';
import '../data/services/simulated_greenhouse_service.dart';
import '../data/services/speech_service.dart';
import '../data/services/supabase_greenhouse_service.dart';
import '../domain/use_cases/automation_use_case.dart';
import '../domain/use_cases/voice_command_use_case.dart';

/// Injeção de dependências: monta os objetos do app na ordem certa.
///
/// Cada `Provider` cria um objeto UMA vez e o deixa disponível para qualquer
/// widget abaixo dele (`context.read<Tipo>()`). A ordem importa: um objeto
/// só pode usar outros que foram declarados ANTES dele na lista.
///
///   Service  →  Repository  →  UseCase  →  ViewModel (criado em cada tela)
List<SingleChildWidget> buildProviders(LocalStorage storage, {bool useSupabase = false}) {
  return [
    // --- Data layer: armazenamento no aparelho (já aberto no main) ---
    Provider<LocalStorage>.value(value: storage),

    // --- Data layer: Services ---
    // Com o Supabase conectado usa o serviço real; senão, o simulador.
    Provider<GreenhouseService>(
      create: (_) => useSupabase
          ? SupabaseGreenhouseService(Supabase.instance.client)
          : SimulatedGreenhouseService(),
      dispose: (_, service) => service.dispose(),
    ),

    // Microfone (reconhecimento de voz do Android).
    Provider<SpeechService>(create: (_) => SpeechService()),

    // --- Data layer: Repositories ---
    Provider<GreenhouseRepository>(
      create: (context) => GreenhouseRepository(service: context.read()),
      dispose: (_, repository) => repository.dispose(),
    ),
    Provider<ProfileRepository>(
      create: (context) => ProfileRepository(service: context.read(), storage: context.read()),
      dispose: (_, repository) => repository.dispose(),
    ),

    // --- Domain layer: Use cases ---
    // `lazy: false` cria o objeto já na abertura do app. O modo automático
    // precisa rodar desde o início, mesmo que ninguém abra a aba Auto.
    Provider<AutomationUseCase>(
      lazy: false,
      create: (context) {
        final storage = context.read<LocalStorage>();
        final greenhouse = context.read<GreenhouseRepository>();
        // Cada mudança de falha vai para o celular (lembrada com o app fechado)
        // e para a tabela `estufa` (colunas falhaSensorSolo e falhaSensorTemp).
        var soil = storage.soilFault;
        var temp = storage.tempFault;
        void sendFaults() => greenhouse.writeFaults(soil: soil, temp: temp);
        final useCase = AutomationUseCase(
          greenhouse: greenhouse,
          profiles: context.read(),
          initialSoilFault: soil,
          onSoilFaultChanged: (fault) {
            soil = fault;
            storage.setSoilFault(fault);
            sendFaults();
          },
          initialTempFault: temp,
          onTempFaultChanged: (fault) {
            temp = fault;
            storage.setTempFault(fault);
            sendFaults();
          },
        )..start();
        sendFaults(); // ao abrir, deixa o banco igual ao que o celular lembra
        return useCase;
      },
      dispose: (_, useCase) => useCase.dispose(),
    ),
    Provider<VoiceCommandUseCase>(
      create: (context) => VoiceCommandUseCase(greenhouse: context.read()),
    ),
  ];
}
