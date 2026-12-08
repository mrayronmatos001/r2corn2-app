# Estufa R2-CORN2 (Flutter, MVVM)

App da mini estufa inteligente R2-CORN2 (unidade 001, UFRN). Visual igual ao protótipo web:
modelo 3D em tela cheia, painel de vidro por cima, bolhas de sensores, 5 abas.

## Como rodar

```
flutter pub get
flutter run
```

Dependências novas: `webview_flutter` (3D), `flutter_svg` (ícones), `google_fonts` (DM Sans / DM Mono).
O `google_fonts` baixa as fontes na primeira execução (precisa de internet nessa vez).

## Arquitetura (Aula 24: MVVM em camadas)

- **View** (`lib/ui/**/*_view.dart`): só desenha e repassa toques.
- **ViewModel** (`*_view_model.dart`): `ChangeNotifier` + `Command`s; formata os dados para a tela.
- **Repository** (`lib/data/repositories`): única fonte da verdade (`GreenhouseRepository`, `ProfileRepository`).
- **Service** (`lib/data/services`): simulado; troque por Supabase implementando `GreenhouseService`.
- **Domain** (`lib/domain`): `AutomationUseCase` (regras e proteções) e `VoiceCommandUseCase`.

## Cena 3D

`assets/scene/scene.html` é a cena Three.js do protótipo, gerada por `tools/build_scene.py`:

```
python3 tools/build_scene.py <index.html da web> <pasta do pacote npm three>
```

A cena só desenha. O `ShellViewModel` manda o estado para ela (`applyState`, `setLayout`...)
e recebe toques pelo canal `Bridge` (`select`, `tap`, `lid`, `ready`).

## O que ainda não existe nesta versão

Modo de testes escondido (7 toques no título), missões/boas-vindas, microfone real (o botão avisa que
está indisponível, e os atalhos de voz funcionam) e Supabase real (o serviço é simulado).
