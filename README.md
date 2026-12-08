# Estufa R2-CORN2 (Flutter, MVVM)

App da mini estufa inteligente R2-CORN2 (unidade 001, UFRN). Visual igual ao protótipo web:
modelo 3D em tela cheia, painel de vidro por cima, bolhas de sensores, 5 abas.

## Como rodar

1. Copie `env.example.json` para `env.json` e preencha com a URL e a chave **publishable**
   do seu projeto Supabase (Settings → API Keys). O `env.json` está no `.gitignore`.
2. Rode:

```
flutter pub get
flutter run --dart-define-from-file=env.json
```

Sem o `env.json` (ou sem internet na abertura) o app não fecha: ele usa o serviço **simulado**.

Dependências: `supabase_flutter` (banco), `webview_flutter` (3D), `flutter_svg` (ícones),
`google_fonts` (DM Sans / DM Mono), `speech_to_text` (microfone), `shared_preferences`
(dados salvos no celular) e `provider` (injeção de dependências).
O `google_fonts` baixa as fontes na primeira execução (precisa de internet nessa vez).

## Supabase

O app lê e escreve uma única linha da tabela `estufa` (unidade 001); o `id` da linha é
descoberto na primeira leitura. Configuração em `lib/config/supabase_config.dart`.

- Use só a chave publishable (antiga "anon"). **Nunca** a `service_role`.
- Quem protege os dados é o RLS da tabela: hoje há políticas de `SELECT` e `UPDATE` para `anon`.
- As falhas de sensor detectadas pelo app vão para as colunas `falhaSensorSolo` e `falhaSensorTemp`.
- A folha "Dados no Supabase" mostra a linha da tabela e as últimas escritas do app.

## Arquitetura (Aula 24: MVVM em camadas)

- **View** (`lib/ui/**/*_view.dart`): só desenha e repassa toques.
- **ViewModel** (`*_view_model.dart`): `ChangeNotifier` + `Command`s; formata os dados para a tela.
- **Repository** (`lib/data/repositories`): única fonte da verdade (`GreenhouseRepository`, `ProfileRepository`).
- **Service** (`lib/data/services`): `SupabaseGreenhouseService` (real) ou `SimulatedGreenhouseService`,
  ambos implementando `GreenhouseService`; `SpeechService` (microfone) e `LocalStorage` (celular).
- **Domain** (`lib/domain`): `AutomationUseCase` (regras e proteções) e `VoiceCommandUseCase`.

## Funcionalidades

- **Abas**: Painel, Controles (modo manual), Automático, Voz e Peças.
- **Automático**: regras por perfil de cultura e proteções contra falha de sensor (solo e temperatura);
  a falha fica salva no celular mesmo com o app fechado.
- **Voz**: microfone real pelo reconhecimento do Android (permissão `RECORD_AUDIO`). A escuta é
  religada sozinha durante pausas, para dar para falar no ritmo normal. Segurar o ícone Voz em
  qualquer aba também ouve. Os atalhos de comando continuam funcionando.
- **Missões e boas-vindas**: na primeira abertura aparecem as missões (pílula "Missões n/8" no topo),
  um tutorial guiado pelas funções do app. O progresso fica salvo no celular.
- **Modo de testes (desenvolvedor)**: toque 7 vezes no título do app. Em Automático, "Simular leituras"
  congela as leituras nos valores escolhidos (ou simula sensor travado) para ver a automação reagir.
  Atenção: com o Supabase ligado, os comandos (bomba, cooler, janela) continuam indo para o banco
  de verdade e podem acionar a estufa real.

## Cena 3D

`assets/scene/scene.html` é a cena Three.js do protótipo, gerada por `tools/build_scene.py`:

```
python3 tools/build_scene.py <index.html da web> <pasta do pacote npm three>
```

A cena só desenha. O `ShellViewModel` manda o estado para ela (`applyState`, `setLayout`...)
e recebe toques pelo canal `Bridge` (`select`, `tap`, `lid`, `ready`).
