import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;

import 'config/dependencies.dart';
import 'config/supabase_config.dart';
import 'data/services/local_storage.dart';
import 'ui/core/app_theme.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  // Necessário antes de usar plugins (como o armazenamento) antes do runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await LocalStorage.open();

  // Conecta ao Supabase. Se falhar (ex.: sem internet na abertura), o app
  // continua com o serviço simulado em vez de fechar.
  var supabaseReady = false;
  if (!SupabaseConfig.configured) {
    debugPrint('Supabase: faltou o env.json. Rode com --dart-define-from-file=env.json (usando simulação).');
  } else {
    try {
    await Supabase.initialize(url: SupabaseConfig.url, anonKey: SupabaseConfig.publishableKey);
    supabaseReady = true;
    } catch (e) {
      debugPrint('Supabase: não foi possível iniciar: $e');
    }
  }

  runApp(
    // MultiProvider coloca todas as dependências acima do app inteiro.
    MultiProvider(
      providers: buildProviders(storage, useSupabase: supabaseReady),
      child: const EstufaApp(),
    ),
  );
}

class EstufaApp extends StatelessWidget {
  const EstufaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'R2CORN2',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Letra do sistema muito grande quebra o painel (textos saem do lugar):
      // aceitamos até 1,25x.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25)),
        child: child!,
      ),
      home: const HomePage(),
    );
  }
}
