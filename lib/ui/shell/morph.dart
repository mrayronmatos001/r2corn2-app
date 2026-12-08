import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Transição "balões do Painel <-> balõezinhos do topo".
///
/// Na web (`setTab` no JavaScript) isto é uma animação do tipo FLIP:
///  1. antes de trocar de aba, anota onde estão os 5 elementos de origem;
///  2. troca de aba;
///  3. anota onde estão os 5 elementos de destino;
///  4. um "fantasma" de cada um voa da origem para o destino (550 ms,
///     escalonado de 30 em 30 ms), enquanto o destino real fica invisível
///     até quase o fim.
///
/// Aqui o [MorphController] guarda as posições e o relógio da animação,
/// [MorphOverlay] desenha os fantasmas e [MorphTarget] controla a opacidade
/// dos elementos reais de destino.
enum MorphKind {
  /// Um dos 5 elementos que recebem um fantasma (bolha ou pílula do topo).
  flight,

  /// A bolha "Envio": não tem balõezinho, só aparece suave.
  rate,

  /// Itens do topo no Painel: aparecem depois que os balões chegam.
  chipFade,
}

class MorphController {
  MorphController(TickerProvider vsync)
      : anim = AnimationController(vsync: vsync, duration: const Duration(milliseconds: totalMs));

  // Tempos da web: D = 550 ms, atraso de 30 ms por item (até o 5º = 120 ms).
  static const double flightMs = 550;
  static const double stepMs = 30;
  static const int totalMs = 670;
  static const Cubic flightCurve = Cubic(.65, 0, .25, 1);

  final AnimationController anim;

  /// Chaves para achar a posição na tela. Bolhas só existem no Painel e as
  /// pílulas só fora dele, então nunca aparecem juntas.
  final List<GlobalKey> bubbleKeys = List.generate(6, (_) => GlobalKey());
  final List<GlobalKey> chipKeys = List.generate(5, (_) => GlobalKey());
  final GlobalKey overlayKey = GlobalKey();

  /// Avisa os widgets quando `running` muda sem a animação andar (início e fim).
  final ValueNotifier<int> _ver = ValueNotifier<int>(0);
  late final Listenable listenable = Listenable.merge([anim, _ver]);

  bool running = false;
  bool toDash = false;
  List<Rect?> _from = const [];
  List<Rect?> _to = const [];
  List<String> _values = const [];

  /// Passo 1: chamar ANTES de trocar de aba.
  ///
  /// Já marca `running`: os elementos de destino nascem invisíveis no primeiro
  /// quadro depois da troca (senão apareceriam por 1 quadro e sumiriam).
  void begin({required bool fromDash, required List<String> values}) {
    toDash = !fromDash;
    _values = values;
    _from = _rects(fromDash ? bubbleKeys : chipKeys);
    _to = const [];
    running = _from.any((r) => r != null);
    if (running) anim.value = 0;
  }

  /// Passos 3 e 4: chamar logo DEPOIS de trocar de aba.
  void commit() {
    if (!running) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _to = _rects(toDash ? bubbleKeys : chipKeys);
      final ok = [for (var i = 0; i < 5; i++) if (_from.length > i && _to.length > i && _from[i] != null && _to[i] != null) i];
      if (ok.isEmpty) {
        running = false;
        _ver.value++;
        return;
      }
      anim.forward(from: 0).whenComplete(() {
        running = false;
        anim.value = 0;
        _ver.value++;
      });
    });
  }

  List<Rect?> _rects(List<GlobalKey> keys) {
    final overlay = overlayKey.currentContext?.findRenderObject();
    if (overlay is! RenderBox || !overlay.attached) return const [];
    return [
      for (var i = 0; i < 5; i++)
        () {
          final ro = keys[i].currentContext?.findRenderObject();
          if (ro is! RenderBox || !ro.attached || !ro.hasSize || ro.size.isEmpty) return null;
          return ro.localToGlobal(Offset.zero, ancestor: overlay) & ro.size;
        }(),
    ];
  }

  double get _ms => anim.value * totalMs;

  /// Progresso (0 a 1) do item [i] dentro dos seus 550 ms.
  double _p(int i) => ((_ms - stepMs * i) / flightMs).clamp(0.0, 1.0).toDouble();

  /// Opacidade do elemento real de destino (a web usa `fill: backwards`).
  double targetOpacity(MorphKind kind, int i) {
    if (!running) return 1;
    switch (kind) {
      case MorphKind.flight:
      case MorphKind.rate:
        final p = _p(kind == MorphKind.rate ? 4 : i);
        return p < .84 ? 0 : ((p - .84) / .16).clamp(0.0, 1.0).toDouble();
      case MorphKind.chipFade:
        if (!toDash) return 1;
        return ((_ms - flightMs * .7) / 320).clamp(0.0, 1.0).toDouble();
    }
  }
}

/// Aplica a opacidade da transição a um elemento de destino e, se tiver
/// [slotKey], deixa o controlador descobrir a posição dele.
class MorphTarget extends StatelessWidget {
  const MorphTarget({super.key, required this.morph, required this.kind, this.index = 0, this.slotKey, required this.child});
  final MorphController morph;
  final MorphKind kind;
  final int index;
  final GlobalKey? slotKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inner = slotKey == null ? child : KeyedSubtree(key: slotKey, child: child);
    return AnimatedBuilder(
      animation: morph.listenable,
      child: inner,
      builder: (context, c) {
        final o = morph.targetOpacity(kind, index);
        return o >= 1 ? c! : Opacity(opacity: o, child: c);
      },
    );
  }
}

/// Camada por cima de tudo que desenha os "fantasmas" voando.
class MorphOverlay extends StatelessWidget {
  const MorphOverlay({super.key, required this.morph});
  final MorphController morph;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox.expand(
        key: morph.overlayKey,
        child: AnimatedBuilder(
          animation: morph.listenable,
          builder: (context, _) {
            if (!morph.running) return const SizedBox.shrink();
            final ghosts = <Widget>[];
            for (var i = 0; i < 5; i++) {
              if (morph._from.length <= i) continue;
              final a = morph._from[i];
              // Antes de medir o destino, o fantasma fica parado onde o elemento estava.
              final b = (morph._to.length > i ? morph._to[i] : null) ?? a;
              if (a == null || b == null) continue;

              final p = morph._p(i);
              final rect = Rect.lerp(a, b, MorphController.flightCurve.transform(p))!;
              // Fica visível até 86 % do trajeto e some até o fim.
              final opacity = p < .86 ? 1.0 : (1 - (p - .86) / .14).clamp(0.0, 1.0).toDouble();
              // O número encolhe de 20 px para 12 px e some na 1ª metade.
              final tp = ((morph._ms - MorphController.stepMs * i) / (MorphController.flightMs * .5)).clamp(0.0, 1.0).toDouble();
              final te = Curves.easeIn.transform(tp);

              ghosts.add(Positioned.fromRect(
                rect: rect,
                child: Opacity(
                  opacity: opacity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0x80142240),
                      border: Border.all(color: const Color(0x805B9BFF)),
                      borderRadius: BorderRadius.circular(rect.height / 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(rect.height / 2),
                      child: Center(
                        child: Opacity(
                          opacity: 1 - te,
                          child: Text(
                            i < morph._values.length ? morph._values[i] : '',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: AppText.mono(20 - 8 * te, w: FontWeight.w500, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ));
            }
            return Stack(clipBehavior: Clip.none, children: ghosts);
          },
        ),
      ),
    );
  }
}

/// Entrada de uma aba: sobe 10 px e aparece em 340 ms, depois de 50 ms
/// (`@keyframes vin` com `.05s` de atraso na web).
class ViewEnter extends StatelessWidget {
  const ViewEnter({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 390),
      builder: (context, t, c) {
        final e = const Cubic(.3, .7, .2, 1).transform(((t * 390 - 50) / 340).clamp(0.0, 1.0).toDouble());
        return Opacity(opacity: e, child: Transform.translate(offset: Offset(0, 10 * (1 - e)), child: c));
      },
      child: child,
    );
  }
}
