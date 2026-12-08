import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/repositories/greenhouse_repository.dart';
import '../data/repositories/profile_repository.dart';
import '../data/services/local_storage.dart';
import '../data/services/speech_service.dart';
import '../domain/use_cases/automation_use_case.dart';
import '../domain/use_cases/voice_command_use_case.dart';
import 'auto/auto_view.dart';
import 'auto/auto_view_model.dart';
import 'controls/controls_view.dart';
import 'controls/controls_view_model.dart';
import 'core/app_icon.dart';
import 'core/app_theme.dart';
import 'core/glass.dart';
import 'core/sheet.dart';
import 'core/widgets.dart';
import 'dashboard/dashboard_view.dart';
import 'dashboard/dashboard_view_model.dart';
import 'parts/parts_view.dart';
import 'shell/missions_dialog.dart';
import 'shell/morph.dart';
import 'shell/scene_view.dart';
import 'shell/shell_view_model.dart';
import 'shell/supabase_sheet.dart';
import 'voice/voice_view.dart';
import 'voice/voice_view_model.dart';

/// Casca do app. Cria os ViewModels (um por tela) e os entrega pelo Provider.
/// `context.read<T>()` busca os repositórios e casos de uso montados em
/// `config/dependencies.dart`.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (c) => ShellViewModel(
            greenhouse: c.read<GreenhouseRepository>(),
            profiles: c.read<ProfileRepository>(),
            automation: c.read<AutomationUseCase>(),
            storage: c.read<LocalStorage>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (c) => DashboardViewModel(
            greenhouse: c.read<GreenhouseRepository>(),
            profiles: c.read<ProfileRepository>(),
            automation: c.read<AutomationUseCase>(),
          ),
        ),
        ChangeNotifierProvider(create: (c) => ControlsViewModel(greenhouse: c.read<GreenhouseRepository>())),
        ChangeNotifierProvider(
          create: (c) => AutoViewModel(
            greenhouse: c.read<GreenhouseRepository>(),
            profiles: c.read<ProfileRepository>(),
            automation: c.read<AutomationUseCase>(),
          ),
        ),
        ChangeNotifierProvider(create: (c) => VoiceViewModel(voice: c.read<VoiceCommandUseCase>(), speech: c.read<SpeechService>())),
      ],
      child: const _Shell(),
    );
  }
}

class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with TickerProviderStateMixin {
  late final MorphController _morph = MorphController(this);
  Timer? _welcomeTimer;

  @override
  void initState() {
    super.initState();
    sceneBusy.addListener(_syncScenePause);
    // No primeiro acesso, as missões se abrem sozinhas depois de ~0,9 s.
    _welcomeTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      if (context.read<ShellViewModel>().welcomePending) _openMissions();
    });
  }

  /// Pausa a cena 3D enquanto uma folha ou janela está aberta por cima dela.
  void _syncScenePause() {
    if (mounted) context.read<ShellViewModel>().setScenePaused(sceneBusy.value > 0);
  }

  @override
  void dispose() {
    sceneBusy.removeListener(_syncScenePause);
    _welcomeTimer?.cancel();
    _morph.anim.dispose();
    super.dispose();
  }

  /// Abre a janela de missões; se a pessoa tocar numa missão, vai para a aba dela.
  Future<void> _openMissions() async {
    final shell = context.read<ShellViewModel>();
    final go = await showMissionsDialog(context, shell);
    shell.closeMissions();
    if (go != null && mounted) _setTab(go);
  }

  /// Troca de aba. Entre o Painel e as outras, os balões voam até o topo (e voltam).
  void _setTab(AppTab next) {
    final shell = context.read<ShellViewModel>();
    final dash = context.read<DashboardViewModel>();
    final prev = shell.tab;
    if (prev == next) {
      // Tocar em Painel estando no Painel também volta para a vista inicial.
      if (next == AppTab.dash) shell.goHome();
      return;
    }
    final morphs = (prev == AppTab.dash) != (next == AppTab.dash) && !MediaQuery.of(context).disableAnimations;
    if (morphs) {
      _morph.begin(fromDash: prev == AppTab.dash, values: [for (final b in dash.bubbles.take(5)) b.value]);
    }
    shell.setTab(next);
    if (morphs) _morph.commit();
  }

  @override
  Widget build(BuildContext context) {
    final shell = context.watch<ShellViewModel>();
    // O DashboardViewModel avisa a cada segundo (leituras novas). Por isso a tela
    // inteira NÃO o observa: só o HUD e as bolhas, via Consumer, são refeitos.
    final media = MediaQuery.of(context);

    // Botão Voltar do Android: primeiro fecha o painel expandido, depois solta a
    // peça escolhida, depois volta ao Painel; só então sai do app.
    final canExit = shell.isDash && shell.selectedPart == null && !shell.expanded;
    return PopScope(
      canPop: canExit,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (shell.expanded) {
          shell.setExpanded(false);
        } else if (shell.selectedPart != null && shell.tab != AppTab.parts) {
          shell.selectPart(null);
        } else {
          _setTab(AppTab.dash);
        }
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Column(children: [
          const _TopBar(),
          Expanded(
            child: Stack(children: [
              // 3D em tela cheia; o resto flutua por cima.
              Positioned.fill(key: const ValueKey('scene'), child: SceneView(viewModel: context.read<ShellViewModel>())),
              Positioned(key: const ValueKey('hud'), top: 4, left: 12, right: 70, child: Consumer<DashboardViewModel>(builder: (context, dash, _) => HudView(dash: dash, shell: shell, morph: _morph, onMissions: _openMissions))),
              Positioned(key: const ValueKey('side'), top: 4, right: 12, child: _SideButtons(shell: shell)),
              if (shell.isDash)
                Positioned(
                  key: const ValueKey('bubbles'),
                  left: 10,
                  right: 10,
                  bottom: 76 + media.padding.bottom,
                  child: Consumer<DashboardViewModel>(
                    builder: (context, dash, _) => BubblesView(
                      bubbles: dash.bubbles,
                      morph: _morph,
                      onTap: (part) => shell.selectPart(part),
                    ),
                  ),
                ),
              Positioned(key: const ValueKey('panel'), left: 0, right: 0, bottom: 0, child: _Panel(shell: shell, onTab: _setTab)),
            ]),
          ),
        ]),
        // Aviso no alto (o `#ntf`), por cima de tudo.
        Positioned(
          top: media.padding.top + 76,
          left: 0,
          right: 0,
          // Só o aviso de missão aceita toque; os outros deixam o toque passar para a tela.
          child: IgnorePointer(ignoring: shell.notice?.opensMissions != true, child: Center(child: _NoticeHost(data: shell.notice, onMissions: _openMissions))),
        ),
        // Os "fantasmas" da transição das bolhas voam por cima de tudo.
        Positioned.fill(child: MorphOverlay(morph: _morph)),
      ]),
    ));
  }
}

// ---------------------------------------------------------------------------
// Cabeçalho
// ---------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 4 + top, 16, 6),
      child: Row(children: [
        ValueListenableBuilder<bool>(
          valueListenable: context.read<ShellViewModel>().connection,
          builder: (context, online, _) => Semantics(
            label: online
                ? 'Conexão com o Supabase: conectado. Ver dados enviados'
                : 'Conexão com o Supabase: sem conexão. Ver dados enviados',
            button: true,
            excludeSemantics: true,
            onTap: () => showSupabaseSheet(context, context.read<ShellViewModel>()),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showSupabaseSheet(context, context.read<ShellViewModel>()),
              // 6 px de folga em volta do ícone de 36: área de toque de 48.
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: SizedBox(
                width: 36,
                height: 36,
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: const Center(child: AppIcon('leaf', size: 22, color: Colors.black, stroke: 2)),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    // O estado não depende só da cor (daltonismo): conectado = ✓ em azul,
                    // sem conexão = ! em vermelho, e o círculo fica maior (18 px).
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: online ? AppColors.blue : AppColors.warn,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black, width: 2),
                      ),
                      child: Center(
                        child: AppIcon(
                          online ? 'check' : 'warn',
                          size: 11,
                          color: online ? Colors.white : Colors.black,
                          stroke: 3,
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 7 toques seguidos aqui ligam/desligam o modo desenvolvedor.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: context.read<ShellViewModel>().tapTitle,
            child: Text('R2-CORN2', style: AppText.sans(17, w: FontWeight.w600, height: 1.1, spacing: 17 * .06)),
          ),
          const SizedBox(height: 2),
          Text('Unidade 001 · Mini estufa', style: AppText.sans(12, color: AppColors.muted)),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Botões laterais (Raio-X, Fios, Girar, Vista inicial)
// ---------------------------------------------------------------------------

class _SideButtons extends StatelessWidget {
  const _SideButtons({required this.shell});
  final ShellViewModel shell;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _RoundButton(icon: 'eye', label: 'Raio-X', pressed: shell.xray, onTap: shell.toggleXray),
      const SizedBox(height: 8),
      _RoundButton(icon: 'plug', label: 'Mostrar fios', pressed: shell.wires, onTap: shell.toggleWires),
      const SizedBox(height: 8),
      _RoundButton(icon: 'rotate', label: 'Girar sozinho', pressed: shell.spin, onTap: shell.toggleSpin),
      const SizedBox(height: 8),
      _RoundButton(icon: 'home', label: 'Vista inicial', onTap: shell.goHome),
    ]);
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap, this.pressed});
  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool? pressed;

  @override
  Widget build(BuildContext context) {
    final on = pressed == true;
    return Semantics(
      label: label,
      button: true,
      toggled: pressed, // Raio-X, fios e giro: o leitor de tela diz se estão ligados
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Glass(
            radius: 14,
            blur: 8,
            color: on ? AppColors.blue : const Color(0x14FFFFFF),
            borderColor: on ? AppColors.blue2 : AppColors.line,
            child: Center(child: AppIcon(icon, size: 22)),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painel inferior e barra de abas
// ---------------------------------------------------------------------------

/// Área rolável do painel. Sempre que uma peça é escolhida (na lista ou na cena 3D),
/// rola até o topo para a descrição aparecer, em vez de ficar escondida acima.
class _PanelScroll extends StatefulWidget {
  const _PanelScroll({required this.shell, required this.child});
  final ShellViewModel shell;
  final Widget child;

  @override
  State<_PanelScroll> createState() => _PanelScrollState();
}

class _PanelScrollState extends State<_PanelScroll> {
  final _controller = ScrollController();
  int _tick = 0;
  AppTab _tab = AppTab.dash;

  @override
  void initState() {
    super.initState();
    _tick = widget.shell.partFocusTick;
    _tab = widget.shell.tab;
  }

  @override
  void didUpdateWidget(covariant _PanelScroll old) {
    super.didUpdateWidget(old);
    // Aba nova: a lista começa sempre no topo (sem herdar a rolagem da aba anterior).
    if (widget.shell.tab != _tab) {
      _tab = widget.shell.tab;
      _tick = widget.shell.partFocusTick;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpTo(0);
      });
      return;
    }
    final t = widget.shell.partFocusTick;
    if (t != _tick) {
      _tick = t;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        _controller.animateTo(0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _controller,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: widget.child,
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.shell, required this.onTab});
  final ShellViewModel shell;
  final ValueChanged<AppTab> onTab;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    final dash = shell.isDash;
    final voice = shell.tab == AppTab.voice;
    final maxFactor = shell.expanded ? .88 : (voice ? .72 : .5);

    final tabs = _TabBar(shell: shell, onTab: onTab);

    // Mesma árvore de widgets no Painel e nas outras abas: assim o AnimatedSize
    // anima a altura ao trocar de aba ou expandir (a web faz isso com
    // `transition: grid-template-rows .25s`).
    return _MeasureHeight(
      onHeight: shell.setPanelHeight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: dash ? screenH : screenH * maxFactor),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 340),
          curve: const Cubic(.3, .7, .2, 1),
          alignment: Alignment.bottomCenter,
          child: DecoratedBox(
            decoration: dash
                ? const BoxDecoration()
                : const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0x99000000), Color(0x99000000), Color(0x00000000)],
                      stops: [0, .55, 1],
                    ),
                  ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!dash) ...[
                Semantics(
                  button: true,
                  label: shell.expanded ? 'Recolher painel' : 'Expandir painel',
                  excludeSemantics: true,
                  onTap: shell.toggleExpanded,
                  child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: shell.toggleExpanded,
                  child: SizedBox(
                    height: 36,
                    width: double.infinity,
                    child: Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0x47FFFFFF), borderRadius: BorderRadius.circular(2)))),
                  ),
                  ),
                ),
                if (voice) ViewEnter(key: const ValueKey('vtop'), child: VoiceTop(shell: shell)),
                Flexible(
                  child: _PanelScroll(
                    shell: shell,
                    // A aba nova sobe 10 px e aparece (a antiga some na hora, como na web).
                    child: ViewEnter(key: ValueKey(shell.tab), child: GlassScope.off(child: _body(shell))),
                  ),
                ),
              ],
              tabs,
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body(ShellViewModel shell) {
    switch (shell.tab) {
      case AppTab.manual:
        return const ControlsView();
      case AppTab.auto:
        return const AutoView();
      case AppTab.voice:
        return const VoiceView();
      case AppTab.parts:
        return PartsView(shell: shell);
      case AppTab.dash:
        return const SizedBox.shrink();
    }
  }
}

/// Mede a altura do filho e avisa depois de desenhar (a cena usa isso para enquadrar).
class _MeasureHeight extends StatefulWidget {
  const _MeasureHeight({required this.onHeight, required this.child});
  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  State<_MeasureHeight> createState() => _MeasureHeightState();
}

class _MeasureHeightState extends State<_MeasureHeight> {
  final _key = GlobalKey();

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) widget.onHeight(box.size.height);
    });
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    // SizeChangedLayoutNotifier avisa a cada quadro em que o tamanho muda
    // (inclusive durante a animação do painel), para a cena acompanhar.
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _measure();
        return false;
      },
      child: SizeChangedLayoutNotifier(child: KeyedSubtree(key: _key, child: widget.child)),
    );
  }
}

class _TabBar extends StatefulWidget {
  const _TabBar({required this.shell, required this.onTab});
  final ShellViewModel shell;
  final ValueChanged<AppTab> onTab;

  static const _tabs = [
    (AppTab.dash, 'pulse', 'Painel'),
    (AppTab.manual, 'sliders', 'Controles'),
    (AppTab.auto, 'cpu', 'Auto'),
    (AppTab.voice, 'mic', 'Voz'),
    (AppTab.parts, 'cube', 'Peças'),
  ];

  @override
  State<_TabBar> createState() => _TabBarState();
}

class _TabBarState extends State<_TabBar> {
  Timer? _holdTimer;
  bool _holding = false; // dedo parado na aba Voz (ícone cresce e fica azul)
  bool _held = false; // o toque longo já abriu o microfone: o "soltar" não troca de aba

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  /// Segurar "Voz" por 450 ms abre o microfone direto, sem trocar de aba.
  void _voiceDown() {
    _held = false;
    _holdTimer?.cancel();
    setState(() => _holding = true);
    _holdTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _held = true;
      setState(() => _holding = false);
      HapticFeedback.mediumImpact();
      context.read<ShellViewModel>().mission('hold');
      startMic(context);
    });
  }

  void _voiceUp() {
    _holdTimer?.cancel();
    if (_holding) setState(() => _holding = false);
  }

  void _tap(AppTab tab) {
    if (tab == AppTab.voice && _held) {
      _held = false;
      return;
    }
    widget.onTab(tab);
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Glass(
      radius: 0,
      blur: 22,
      color: const Color(0xCC0A0A0C),
      borderRadius: BorderRadius.zero,
      borderColor: Colors.transparent,
      child: Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + bottom),
        child: Row(children: [
          for (final t in _TabBar._tabs)
            Expanded(
              child: Semantics(
                selected: shell.tab == t.$1,
                button: true,
                label: t.$3,
                // Quem usa leitor de tela não consegue "segurar" a aba: oferece o toque longo como ação.
                hint: t.$1 == AppTab.voice ? 'Toque duas vezes e segure para falar um comando' : null,
                excludeSemantics: true,
                onTap: () => _tap(t.$1),
                onLongPress: t.$1 == AppTab.voice ? () => startMic(context) : null,
                child: Listener(
                  onPointerDown: t.$1 == AppTab.voice ? (_) => _voiceDown() : null,
                  onPointerUp: t.$1 == AppTab.voice ? (_) => _voiceUp() : null,
                  onPointerCancel: t.$1 == AppTab.voice ? (_) => _voiceUp() : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tap(t.$1),
                    child: SizedBox(
                      height: 52,
                      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                        if (shell.tab == t.$1)
                          Positioned(
                            top: -7,
                            child: Container(
                              width: 22,
                              height: 3,
                              decoration: const BoxDecoration(
                                color: AppColors.blue2,
                                borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                              ),
                            ),
                          ),
                        _tabContent(t, selected: shell.tab == t.$1, hold: t.$1 == AppTab.voice && _holding),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _tabContent((AppTab, String, String) t, {required bool selected, required bool hold}) {
    final target = (selected || hold) ? Colors.white : AppColors.muted;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: target),
      duration: const Duration(milliseconds: 200),
      builder: (context, c, _) => Column(mainAxisSize: MainAxisSize.min, children: [
        // Segurando, o ícone cresce devagar (1,2x em .45 s) e fica azul claro.
        AnimatedScale(
          scale: hold ? 1.2 : 1,
          duration: Duration(milliseconds: hold ? 450 : 200),
          curve: Curves.easeOut,
          child: AppIcon(t.$2, size: 24, color: hold ? AppColors.blue2 : (c ?? AppColors.muted)),
        ),
        const SizedBox(height: 2),
        Text(t.$3, style: AppText.sans(11, color: c ?? AppColors.muted)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Aviso no alto da tela
// ---------------------------------------------------------------------------

class _NoticeHost extends StatefulWidget {
  const _NoticeHost({required this.data, required this.onMissions});
  final NoticeData? data;
  final VoidCallback onMissions;

  @override
  State<_NoticeHost> createState() => _NoticeHostState();
}

class _NoticeHostState extends State<_NoticeHost> {
  NoticeData? _last;

  @override
  Widget build(BuildContext context) {
    if (widget.data != null) _last = widget.data;
    final shown = widget.data != null;
    final last = _last;
    final width = MediaQuery.of(context).size.width * .92;
    void onMissionsTap() {
      HapticFeedback.selectionClick();
      widget.onMissions();
    }

    return AnimatedSlide(
      duration: const Duration(milliseconds: 250),
      offset: shown ? Offset.zero : const Offset(0, -.2),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: shown ? 1 : 0,
        child: last == null
            ? const SizedBox.shrink()
            : SizedBox(
                width: width.clamp(0, 360).toDouble(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: last.opensMissions ? onMissionsTap : null,
                  child: Notice(title: last.title, text: last.text, kind: last.kind, icon: last.icon, meta: last.meta, shadow: true),
                ),
              ),
      ),
    );
  }
}
