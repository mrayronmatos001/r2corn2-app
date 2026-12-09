import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_icon.dart';
import '../core/app_theme.dart';
import '../core/glass.dart';
import '../core/widgets.dart';
import '../shell/missions_dialog.dart';
import '../shell/morph.dart';
import '../shell/shell_view_model.dart';
import 'dashboard_view_model.dart';

const _textShadow = [Shadow(color: Color(0xE6000000), blurRadius: 8, offset: Offset(0, 1)), Shadow(color: Color(0xCC000000), blurRadius: 2)];

/// Topo da cena: no Painel mostra o estado dos atuadores (toque liga/desliga);
/// nas outras abas mostra as pílulas de sensores. Embaixo ficam os alertas fixos.
class HudView extends StatelessWidget {
  const HudView({super.key, required this.dash, required this.shell, required this.morph, required this.onMissions});
  final DashboardViewModel dash;
  final ShellViewModel shell;
  final MorphController morph;
  final VoidCallback onMissions;

  @override
  Widget build(BuildContext context) {
    final s = dash.state;
    final auto = s.isAutomatic;
    final chips = <Widget>[];
    if (shell.isDash) {
      chips.addAll([
        _DashChip(on: auto, text: 'Modo ${auto ? 'automático' : 'manual'}', onTap: dash.toggleMode.execute),
        _DashChip(on: s.pumpOn, text: 'Bomba ${s.pumpOn ? 'ligada' : 'desligada'}', onTap: dash.togglePump.execute),
        _DashChip(on: s.fanOn, text: 'Cooler ${s.fanOn ? 'ligado' : 'desligado'}', onTap: dash.toggleFan.execute),
        _WindowChip(
          angle: s.windowAngle,
          locked: auto || s.maxVentilation,
          onLockedTap: () => shell.toggle('door'),
          onAngle: (a) => dash.setWindow.execute(a),
        ),
        if (s.ecoMode) const _DashChip(on: true, text: 'Econômico'),
        if (s.maxVentilation) const _DashChip(on: true, text: 'Ventilação máxima'),
        if (shell.testActive) const _DashChip(on: true, text: 'Modo de testes'),
      ]);
      // Os itens do Painel aparecem depois que os balões chegam à tela.
      for (var i = 0; i < chips.length; i++) {
        chips[i] = MorphTarget(morph: morph, kind: MorphKind.chipFade, child: chips[i]);
      }
    } else {
      final pills = dash.sensorPills;
      chips.addAll([
        for (var i = 0; i < pills.length; i++)
          MorphTarget(morph: morph, kind: MorphKind.flight, index: i, slotKey: i < 5 ? morph.chipKeys[i] : null, child: _SensorPill(pills[i])),
        if (shell.testActive) const _TestPill(),
      ]);
    }
    final transient = dash.transientAlert;
    // Primeiro o aviso que some sozinho; quando ele sai, aparece o permanente (nunca os dois juntos).
    final alerts = transient == null ? dash.persistentAlerts : const <DashboardAlert>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: shell.isDash ? 16 : 6, runSpacing: shell.isDash ? 0 : 6, children: chips),
      for (final a in alerts)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: a.level != null
                ? _WaterAlert(title: a.title, text: a.text, level: a.level!)
                : Notice(
                    kind: NoticeKind.warn,
                    title: a.title,
                    text: a.text,
                    buttonLabel: a.releaseLabel,
                    onButton: a.canRelease ? () => dash.release(a.releaseKey!) : null,
                  ),
          ),
        ),
      if (transient != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Notice(kind: transient.warning ? NoticeKind.warn : NoticeKind.info, title: transient.title, text: transient.text),
          ),
        ),
      if (shell.missionsPillVisible)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: MissionsPill(shell: shell, onTap: onMissions),
        ),
    ]);
  }
}

/// Alerta do reservatório: ícone de água, nível em número grande e um medidor com as
/// marcas de 15 % (bomba bloqueia) e 25 % (alerta). Âmbar de 15 a 25 %, vermelho abaixo de 15 %.
class _WaterAlert extends StatelessWidget {
  const _WaterAlert({required this.title, required this.text, required this.level});
  final String title;
  final String text;
  final double level;

  static const _amber = Color(0xFFFFB454);

  @override
  Widget build(BuildContext context) {
    final blocked = level < 15;
    final tone = blocked ? AppColors.warn : _amber;
    final pct = (level.clamp(0, 100)) / 100;
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title. $text. Nível de água em ${level.round()} por cento.',
      excludeSemantics: true,
      child: Glass(
      radius: 18,
      blur: 18,
      color: const Color(0xE610121A),
      borderColor: tone.withValues(alpha: .45),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tone.withValues(alpha: .18), shape: BoxShape.circle),
            child: Center(child: AppIcon('waves', size: 20, color: tone)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: AppText.sans(14, w: FontWeight.w600, height: 1.25)),
              const SizedBox(height: 1),
              Text(text, style: AppText.sans(12.5, color: AppColors.muted, height: 1.35)),
            ]),
          ),
          const SizedBox(width: 10),
          Text('${level.round()} %', style: AppText.mono(20, w: FontWeight.w600, color: tone)),
        ]),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 10,
            child: Stack(alignment: Alignment.centerLeft, children: [
              Container(
                height: 6,
                decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(3)),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: pct.toDouble()),
                duration: const Duration(milliseconds: 600),
                builder: (context, v, _) => Container(
                  width: w * v,
                  height: 6,
                  decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(3)),
                ),
              ),
              for (final mark in const [.15, .25])
                Positioned(left: w * mark - 1, child: Container(width: 2, height: 10, color: const Color(0x99FFFFFF))),
            ]),
          );
        }),
        const SizedBox(height: 4),
        Row(children: [
          Text('0', style: AppText.mono(11, color: AppColors.muted)),
          const Spacer(),
          Text('15 % bloqueia · 25 % avisa', style: AppText.mono(11, color: AppColors.muted)),
          const Spacer(),
          Text('100', style: AppText.mono(11, color: AppColors.muted)),
        ]),
      ]),
      ),
    );
  }
}

/// Pílula "Modo de testes" das abas fora do Painel.
class _TestPill extends StatelessWidget {
  const _TestPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x662C6FE0),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x805B9BFF)),
      ),
      child: Text('Modo de testes', style: AppText.sans(13, w: FontWeight.w500)),
    );
  }
}

/// Texto com bolinha (`#main.dash #chips .pill`): bolinha azul brilhante quando ligado.
class _DashChip extends StatelessWidget {
  const _DashChip({required this.on, required this.text, this.onTap});
  final bool on;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.blue2 : const Color(0x4DFFFFFF),
              boxShadow: on ? const [BoxShadow(color: AppColors.blue2, blurRadius: 8)] : null,
            ),
          ),
          const SizedBox(width: 7),
          Text(text, style: AppText.sans(13, w: FontWeight.w500, color: on ? Colors.white : AppColors.muted).copyWith(shadows: _textShadow)),
        ]),
      ),
      ),
    );
  }
}

/// Chip da janela com mini trilho: toque define o ângulo, arrastar ajusta ao vivo.
class _WindowChip extends StatefulWidget {
  const _WindowChip({required this.angle, required this.locked, required this.onLockedTap, required this.onAngle});
  final double angle;
  final bool locked;
  final VoidCallback onLockedTap;
  final ValueChanged<double> onAngle;

  @override
  State<_WindowChip> createState() => _WindowChipState();
}

class _WindowChipState extends State<_WindowChip> {
  double? _drag;
  bool _dragging = false;

  double _fromDx(double dx, double w) => (dx / w).clamp(0.0, 1.0) * 180;

  @override
  Widget build(BuildContext context) {
    final angle = (_drag ?? widget.angle).round();
    final on = angle > 10;
    final p = angle / 180;
    return LayoutBuilder(builder: (context, _) {
      const w = 176.0;
      void nudge(int dir) {
        if (widget.locked) {
          widget.onLockedTap();
          return;
        }
        widget.onAngle((angle + dir * 15).clamp(0, 180).toDouble());
      }

      return Semantics(
        label: 'Janela',
        value: '$angle graus',
        hint: widget.locked ? 'Bloqueada no modo automático. Toque para saber como liberar' : null,
        enabled: !widget.locked,
        onTap: widget.locked ? widget.onLockedTap : null,
        onIncrease: widget.locked ? null : () => nudge(1),
        onDecrease: widget.locked ? null : () => nudge(-1),
        excludeSemantics: true,
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (widget.locked) {
            widget.onLockedTap();
          } else {
            widget.onAngle(_fromDx(d.localPosition.dx, w).roundToDouble());
          }
        },
        onHorizontalDragStart: widget.locked ? null : (_) => setState(() => _dragging = true),
        onHorizontalDragUpdate: widget.locked
            ? null
            : (d) {
                final a = _fromDx(d.localPosition.dx, w).roundToDouble();
                setState(() => _drag = a);
                widget.onAngle(a);
              },
        onHorizontalDragEnd: (_) => setState(() {
          _dragging = false;
          _drag = null;
        }),
        onHorizontalDragCancel: () => setState(() {
          _dragging = false;
          _drag = null;
        }),
        child: SizedBox(
          width: w,
          height: 40,
          child: Stack(children: [
            Positioned(
              left: 0,
              top: 8,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? AppColors.blue2 : const Color(0x4DFFFFFF),
                    boxShadow: on ? const [BoxShadow(color: AppColors.blue2, blurRadius: 8)] : null,
                  ),
                ),
                const SizedBox(width: 7),
                Text('Janela ', style: AppText.sans(13, w: FontWeight.w500, color: on ? Colors.white : AppColors.muted).copyWith(shadows: _textShadow)),
                Text('$angle°', style: AppText.sans(13, w: FontWeight.w500, color: Colors.white).copyWith(shadows: _textShadow)),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              height: 2,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2))),
                FractionallySizedBox(
                  widthFactor: p,
                  child: Container(decoration: BoxDecoration(color: AppColors.blue2, borderRadius: BorderRadius.circular(2))),
                ),
                Positioned(
                  left: (w * p) - 5.5,
                  top: -4.5,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: _dragging ? 1 : 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 1))]),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        ),
      );
    });
  }
}

/// Pílula de vidro com ícone e valor (`.pill.sp`), usada fora do Painel.
class _SensorPill extends StatelessWidget {
  const _SensorPill(this.data);
  final SensorPillData data;

  @override
  Widget build(BuildContext context) {
    final warn = data.warn;
    return Semantics(
      // O alerta não pode depender só da cor vermelha: o leitor de tela diz "atenção".
      label: '${data.label} ${data.text}${warn ? ', atenção' : ''}',
      excludeSemantics: true,
      child: Glass(
        radius: 999,
        blur: 8,
        color: warn ? const Color(0x14FFFFFF) : const Color(0x292C6FE0),
        borderColor: warn ? const Color(0x8CFF6B6B) : const Color(0x735B9BFF),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(data.icon, size: 14, color: warn ? AppColors.warn : Colors.white),
          const SizedBox(width: 5),
          Text(data.text, style: AppText.mono(12, w: FontWeight.w500, color: warn ? AppColors.warn : Colors.white)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bolhas do Painel
// ---------------------------------------------------------------------------

/// Grade de bolhas (3 x 2, ou 4 + 3 com a bateria) de vidro com anel de progresso, flutuando de leve.
class BubblesView extends StatefulWidget {
  const BubblesView({super.key, required this.bubbles, required this.onTap, required this.morph});
  final List<BubbleData> bubbles;
  final ValueChanged<String> onTap;
  final MorphController morph;

  @override
  State<BubblesView> createState() => _BubblesViewState();
}

class _BubblesViewState extends State<BubblesView> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remover animações" do Android: as bolhas ficam paradas.
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
      _bob.value = 0;
    } else if (!_bob.isAnimating) {
      _bob.repeat();
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final n = widget.bubbles.length;
      final cols = n > 6 ? (n / 2).ceil() : 3;
      const gapX = 8.0;
      final cell = math.max(0.0, (c.maxWidth - gapX * (cols - 1)) / cols);
      final size = math.min(cell, 124.0);
      final rows = <Widget>[];
      for (var start = 0; start < n; start += cols) {
        final end = math.min(start + cols, n);
        if (start > 0) rows.add(const SizedBox(height: 10));
        rows.add(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = start; i < end; i++) ...[
            if (i > start) const SizedBox(width: gapX),
            SizedBox(width: cell, child: Center(child: _bubble(widget.bubbles[i], i, size))),
          ],
        ]));
      }
      return Column(mainAxisSize: MainAxisSize.min, children: rows);
    });
  }

  /// Cada bolha avisa a transição de aba onde está (as 5 primeiras voam para o
  /// topo; "Envio" e "Bateria" só aparecem suaves).
  Widget _bubble(BubbleData b, int index, double size) {
    return MorphTarget(
      morph: widget.morph,
      kind: index < 5 ? MorphKind.flight : MorphKind.rate,
      index: index,
      slotKey: index < 5 ? widget.morph.bubbleKeys[index] : null,
      child: _bubbleBody(b, index, size),
    );
  }

  Widget _bubbleBody(BubbleData b, int index, double size) {
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) {
        // Cada bolha começa em um ponto diferente do ciclo de 6 s (delays de -1 s a -5 s).
        final t = (_bob.value + index / widget.bubbles.length) % 1.0;
        final dy = -4 * math.sin(t * math.pi); // 0 -> -4 -> 0, como o keyframe `bob`
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: RepaintBoundary(child: Semantics(
        button: b.part != null,
        label: '${b.label} ${b.value} ${b.unit}${b.warn ? ', atenção' : ''}',
        excludeSemantics: true,
        onTap: b.part == null ? null : () => widget.onTap(b.part!),
        child: GestureDetector(
        onTap: b.part == null ? null : () => widget.onTap(b.part!),
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 32, offset: Offset(0, 10))]),
          child: Glass(
            shape: BoxShape.circle,
            // Sem desfoque: as bolhas balançam o tempo todo e cada desfoque em movimento
            // obriga a GPU a reborrar a cena 3D a cada quadro (6 bolhas x 60 quadros/s).
            blur: 0,
            borderColor: const Color(0x24FFFFFF),
            gradient: const RadialGradient(
              center: Alignment(-.4, -.52),
              radius: 1.0,
              colors: [Color(0x2BFFFFFF), Color(0x0DFFFFFF), Color(0x05FFFFFF)],
              stops: [0, .58, 1],
            ),
            // O arco anima por 600 ms quando o valor muda (`transition: background .6s` na web).
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: b.percent),
              duration: const Duration(milliseconds: 600),
              builder: (context, p, child) => CustomPaint(
                painter: _RingPainter(percent: p, warn: b.warn),
                child: child,
              ),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(b.icon, size: 16, color: AppColors.muted),
                  const SizedBox(height: 3),
                  Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(b.value, style: AppText.sans((size * .24).clamp(22.0, 30.0), w: FontWeight.w500, height: 1)),
                    const SizedBox(width: 2),
                    Text(b.unit, style: AppText.sans(12, color: AppColors.muted)),
                  ]),
                  const SizedBox(height: 3),
                  Text(b.label, style: AppText.sans(11, color: AppColors.muted)),
                ]),
              ),
            ),
          ),
        ),
      ))),
    );
  }
}

/// Anel de 4 px a 5 px da borda: trilho claro e arco que começa no topo (como `conic-gradient`).
class _RingPainter extends CustomPainter {
  _RingPainter({required this.percent, required this.warn});
  final double percent;
  final bool warn;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 5.0;
    const stroke = 4.0;
    final rect = Rect.fromLTWH(inset + stroke / 2, inset + stroke / 2, size.width - 2 * inset - stroke, size.height - 2 * inset - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0x14FFFFFF);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = warn ? AppColors.warn : AppColors.blue2;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * (percent / 100), false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.percent != percent || old.warn != warn;
}
