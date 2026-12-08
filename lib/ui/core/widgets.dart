import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_icon.dart';
import 'app_theme.dart';
import 'glass.dart';

/// Rótulo de seção (classe `.sh` do CSS): mono, caixa alta, espaçado.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.top = 16});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(0, top, 0, 8),
      // Título de seção: o leitor de tela permite pular de título em título.
      child: Semantics(
        header: true,
        label: text,
        excludeSemantics: true,
        child: Text(
          text.toUpperCase(),
          style: AppText.mono(11, w: FontWeight.w500, color: const Color(0xFFC9C9D0), spacing: 1.1).copyWith(
            shadows: const [Shadow(color: Colors.black, blurRadius: 10), Shadow(color: Color(0xD9000000), blurRadius: 3)],
          ),
        ),
      ),
    );
  }
}

/// Texto pequeno de rodapé / explicação (`.foot`, `.rf`, `.lead`).
class FootText extends StatelessWidget {
  const FootText(this.text, {super.key, this.size = 12, this.top = 12});
  final String text;
  final double size;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Text(text,
          style: AppText.sans(size, color: const Color(0xFFC9C9D0), height: 1.45).copyWith(
            shadows: const [Shadow(color: Colors.black, blurRadius: 10), Shadow(color: Color(0xD9000000), blurRadius: 3)],
          )),
    );
  }
}

/// Interruptor de 54x32 (`.sw`).
/// Encolhe o filho para 96 % enquanto o dedo está sobre ele (o `:active{scale:.96}` da web).
/// Usa `Listener`, então não atrapalha os toques do filho.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? .96 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class GSwitch extends StatelessWidget {
  const GSwitch({super.key, required this.on, required this.onChanged, this.label});
  final bool on;
  final VoidCallback? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      toggled: on,
      enabled: onChanged != null,
      onTap: onChanged,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!();
              },
        child: PressScale(
          enabled: onChanged != null,
          child: SizedBox(
          width: 54,
          height: 48, // área de toque de 48 (o trilho desenhado continua com 32)
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 54,
              height: 32,
              decoration: BoxDecoration(
                color: on ? AppColors.blue : const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  ),
                ),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// Botão azul arredondado (`.act2`); vira contorno quando é "Parar".
class PillAction extends StatelessWidget {
  const PillAction({super.key, required this.label, required this.onTap, this.outlined = false});
  final String label;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        // 4 px de folga em cima e embaixo: o botão desenhado tem 40, o toque 48.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: PressScale(
            enabled: onTap != null,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: outlined ? Colors.transparent : AppColors.blue,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: outlined ? const Color(0x40FFFFFF) : Colors.transparent),
              ),
              child: Text(label, style: AppText.sans(14, w: FontWeight.w500, color: Colors.white)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de controle (`.row`): ícone, título/subtítulo e interruptor ou botão.
class GRow extends StatelessWidget {
  const GRow({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.on,
    this.disabled = false,
    this.onSelect,
    this.onSwitch,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.onTap,
  });

  final String icon;
  final String title;
  final String sub;
  final bool on;
  final bool disabled;
  final VoidCallback? onSelect;
  final VoidCallback? onSwitch;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget end;
    if (trailing != null) {
      end = trailing!;
    } else if (actionLabel != null) {
      end = PillAction(label: on ? 'Parar' : actionLabel!, outlined: on, onTap: onAction);
    } else {
      end = GSwitch(on: on, label: title, onChanged: disabled ? null : onSwitch);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: disabled ? .5 : 1,
        child: Glass(
          padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
          child: Row(children: [
            Expanded(
              child: Semantics(
                button: (onTap ?? onSelect) != null,
                label: '$title. $sub',
                excludeSemantics: true,
                onTap: onTap ?? onSelect,
                child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap ?? onSelect,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(children: [
                      IconBox(icon: icon, on: on),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title, style: AppText.sans(15, w: FontWeight.w600)),
                          Text(sub, style: AppText.sans(13, color: AppColors.muted, height: 1.45)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              ),
            ),
            const SizedBox(width: 10),
            end,
          ]),
        ),
      ),
    );
  }
}

/// Quadradinho do ícone (`.ico`): 42x42, azul quando ligado.
class IconBox extends StatelessWidget {
  const IconBox({super.key, required this.icon, this.on = false, this.size = 42, this.iconSize = 22});
  final String icon;
  final bool on;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: on ? AppColors.blue : AppColors.glass2,
        borderRadius: BorderRadius.circular(size * 12 / 42),
      ),
      child: Center(child: AppIcon(icon, size: iconSize)),
    );
  }
}

/// Aviso do app (`.nt`): ícone redondo, título, texto e botão opcional.
enum NoticeKind { info, ok, warn }

class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.title,
    this.text,
    this.kind = NoticeKind.info,
    this.icon,
    this.meta,
    this.buttonLabel,
    this.onButton,
    this.inline = false,
    this.shadow = false,
  });

  final String title;
  final String? text;
  final NoticeKind kind;
  final String? icon;
  final String? meta;
  final String? buttonLabel;
  final VoidCallback? onButton;
  final bool inline;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final border = switch (kind) {
      NoticeKind.ok => const Color(0x615B9BFF),
      NoticeKind.warn => const Color(0x6BFF6B6B),
      NoticeKind.info => AppColors.line,
    };
    final iconBg = switch (kind) {
      NoticeKind.ok => AppColors.blue,
      NoticeKind.warn => const Color(0x29FF6B6B),
      NoticeKind.info => const Color(0x1FFFFFFF),
    };
    final iconColor = kind == NoticeKind.warn ? AppColors.warn : Colors.white;
    final ic = icon ?? switch (kind) { NoticeKind.ok => 'check', NoticeKind.warn => 'warn', NoticeKind.info => 'info' };
    // `liveRegion`: quando o aviso aparece, o leitor de tela lê sozinho.
    return Padding(
      padding: EdgeInsets.only(bottom: inline ? 12 : 0),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Glass(
        radius: 18,
        blur: 18,
        color: const Color(0xE610121A),
        borderColor: border,
        shadows: shadow ? const [BoxShadow(color: Color(0x80000000), blurRadius: 34, offset: Offset(0, 12))] : null,
        padding: const EdgeInsets.fromLTRB(11, 11, 14, 11),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Center(child: AppIcon(ic, size: 18, color: iconColor)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: AppText.sans(14, w: FontWeight.w600, height: 1.25)),
              if (text != null) Text(text!, style: AppText.sans(12.5, color: AppColors.muted, height: 1.35)),
              if (buttonLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Semantics(
                    button: true,
                    enabled: onButton != null,
                    label: buttonLabel,
                    excludeSemantics: true,
                    onTap: onButton,
                    child: GestureDetector(
                      onTap: onButton,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0x14FFFFFF),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0x38FFFFFF)),
                        ),
                        child: Text(buttonLabel!, style: AppText.sans(13, w: FontWeight.w600, color: Colors.white)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (meta != null) ...[
            const SizedBox(width: 12),
            Text(meta!, style: AppText.mono(12, w: FontWeight.w500, color: AppColors.blue2)),
          ],
        ]),
      ),
      ),
    );
  }
}

/// Chip (`.chip`): pílula de vidro; azulada quando selecionada.
class GChip extends StatelessWidget {
  const GChip({super.key, required this.label, required this.onTap, this.selected = false, this.leading});
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: PressScale(
        child: Glass(
        radius: 999,
        color: selected ? const Color(0x612C6FE0) : AppColors.rowGlass,
        borderColor: selected ? AppColors.blue2 : const Color(0x1AFFFFFF),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            Text(label, style: AppText.sans(13)),
          ]),
        ),
      )),
      ),
    );
  }
}

/// Controle segmentado Manual / Automático com o "polegar" branco deslizando (`.seg`).
class Seg extends StatelessWidget {
  const Seg({super.key, required this.index, required this.labels, required this.onChanged});
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        radius: 14,
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth / labels.length;
          return SizedBox(
            height: 48,
            child: Stack(children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: const Cubic(.3, .7, .2, 1),
                left: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12))),
              ),
              Row(children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      label: labels[i],
                      excludeSemantics: true,
                      onTap: () => onChanged(i),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            style: AppText.sans(15, w: FontWeight.w600, color: i == index ? Colors.black : AppColors.muted),
                            child: Text(labels[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ]),
          );
        }),
      ),
    );
  }
}

/// Bloco de limite com título, valor em azul, slider fino e extremos (`.lm`).
class LimitBlock extends StatelessWidget {
  const LimitBlock({
    super.key,
    required this.icon,
    required this.title,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.leftLabel,
    required this.rightLabel,
    this.onChangeEnd,
    this.enabled = true,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 10),
  });

  final String icon;
  final String title;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final String leftLabel;
  final String rightLabel;
  final bool enabled;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(children: [
        Row(children: [
          AppIcon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppText.sans(14, w: FontWeight.w500))),
          Text(valueText, style: AppText.mono(14, w: FontWeight.w500, color: AppColors.blue2)),
        ]),
        const SizedBox(height: 6),
        FlatSlider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: enabled ? onChanged : null,
          onChangeEnd: onChangeEnd,
          semanticLabel: title,
          semanticValue: valueText,
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(leftLabel, style: AppText.mono(11, color: AppColors.muted)),
          Text(rightLabel, style: AppText.mono(11, color: AppColors.muted)),
        ]),
      ]),
    );
  }
}

/// Slider fino do protótipo: trilho de 3 px, parte ativa azul clara, bolinha branca de 22 px.
///
/// Como ele responde ao dedo (feito para ser fácil de usar, mesmo com o dedo grosso):
///  * arrastar a partir da bolinha (ou de perto dela, 24 px) move a bolinha sem pular;
///  * arrastar a partir de qualquer outro ponto da barra leva a bolinha para baixo do dedo;
///  * só tocar na barra, longe da bolinha, faz a bolinha DESLIZAR até lá (220 a 450 ms),
///    como o `smoothTrack` da web.
/// Os eventos são lidos direto do toque (sem esperar a "folga" de 18 px do Flutter),
/// então a bolinha acompanha o dedo desde o primeiro milímetro.
class FlatSlider extends StatefulWidget {
  const FlatSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
    this.onChangeEnd,
    this.semanticLabel,
    this.semanticValue,
  });

  /// Nome e valor lidos pelo leitor de tela (ex.: "Janela", "90°").
  final String? semanticLabel;
  final String? semanticValue;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  State<FlatSlider> createState() => _FlatSliderState();
}

class _FlatSliderState extends State<FlatSlider> with SingleTickerProviderStateMixin {
  static const _thumb = 11.0; // raio da bolinha (e folga nas pontas do trilho)
  late final AnimationController _anim = AnimationController(vsync: this);
  double _from = 0;
  double _to = 0;
  double _cur = 0; // valor durante o gesto
  double _width = 0;
  double _downX = 0;
  double _offset = 0; // distância entre o dedo e o centro da bolinha ao tocar nela
  bool _grab = false; // começou o toque na bolinha
  bool _moved = false;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      final k = Curves.easeOutCubic.transform(_anim.value);
      widget.onChanged?.call(_from + (_to - _from) * k);
    });
    _anim.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onChanged?.call(_to);
        widget.onChangeEnd?.call(_to);
      }
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  double get _track => _width - 2 * _thumb;

  double _valueAt(double x) {
    final mn = widget.min;
    final mx = widget.max;
    final f = ((x - _thumb) / _track).clamp(0.0, 1.0);
    var v = mn + f * (mx - mn);
    final d = widget.divisions;
    if (d != null && d > 0) {
      final step = (mx - mn) / d;
      v = mn + ((v - mn) / step).round() * step;
    }
    return v.clamp(mn, mx).toDouble();
  }

  double _thumbX(double v) => _thumb + (v - widget.min) / (widget.max - widget.min) * _track;

  void _down(PointerDownEvent e) {
    _anim.stop();
    if (widget.onChanged == null || _track <= 0 || widget.max <= widget.min) return;
    _cur = widget.value.clamp(widget.min, widget.max).toDouble();
    _downX = e.localPosition.dx;
    _moved = false;
    final tx = _thumbX(_cur);
    _grab = (_downX - tx).abs() <= 24;
    _offset = _grab ? tx - _downX : 0;
  }

  void _move(PointerMoveEvent e) {
    if (widget.onChanged == null || _track <= 0) return;
    final x = e.localPosition.dx;
    if (!_moved && (x - _downX).abs() < 3) return; // ainda é só um toque
    _moved = true;
    final v = _valueAt(x + _offset);
    if (v != _cur) {
      _cur = v;
      widget.onChanged!(v);
    }
  }

  void _up(PointerUpEvent e) {
    if (widget.onChanged == null || _track <= 0) return;
    if (_moved) {
      widget.onChangeEnd?.call(_cur);
      return;
    }
    if (_grab) return; // tocou na própria bolinha: nada a fazer
    final to = _valueAt(e.localPosition.dx);
    final from = _cur;
    if ((to - from).abs() < 1e-9) return;
    _from = from;
    _to = to;
    final ms = ((to - from).abs() / (widget.max - widget.min) * 900).clamp(220.0, 450.0);
    _anim.duration = Duration(milliseconds: ms.round());
    _anim.forward(from: 0);
  }

  void _cancel(PointerCancelEvent e) {
    if (_moved) widget.onChangeEnd?.call(_cur);
  }

  /// Passo usado pelos gestos de "aumentar/diminuir" do leitor de tela:
  /// 1/20 do percurso (ou o passo do slider, se for maior).
  void _nudge(int dir) {
    final onChanged = widget.onChanged;
    if (onChanged == null || widget.max <= widget.min) return;
    final range = widget.max - widget.min;
    final coarse = range / 20;
    final d = widget.divisions;
    final step = (d != null && d > 0) ? math.max(range / d, coarse) : coarse;
    final v = (widget.value + dir * step).clamp(widget.min, widget.max).toDouble();
    onChanged(v);
    widget.onChangeEnd?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      value: widget.semanticValue,
      enabled: widget.onChanged != null,
      onIncrease: widget.onChanged == null ? null : () => _nudge(1),
      onDecrease: widget.onChanged == null ? null : () => _nudge(-1),
      // O desenho em si não é lido: o nó acima já diz tudo.
      child: ExcludeSemantics(child: _buildSlider(context)),
    );
  }

  Widget _buildSlider(BuildContext context) {
    final onChanged = widget.onChanged;
    return LayoutBuilder(builder: (context, c) {
      _width = c.maxWidth;
      return GestureDetector(
        // Segura os arrastos horizontais para a lista rolável em volta não roubar o gesto.
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: onChanged == null ? null : (_) {},
        onHorizontalDragUpdate: onChanged == null ? null : (_) {},
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          child: SizedBox(
            height: 40, // área de toque mais alta (antes 30) para o dedo acertar
            child: Center(
              child: SizedBox(
                height: 30,
                // O Slider só desenha (e fala com leitores de tela); o toque é tratado acima.
                child: IgnorePointer(
                  child: SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 3,
                      activeTrackColor: AppColors.blue2,
                      inactiveTrackColor: const Color(0x33FFFFFF),
                      thumbColor: onChanged == null ? const Color(0xFFBBBBBB) : Colors.white,
                      overlayColor: Colors.transparent,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 4, pressedElevation: 4),
                      trackShape: const RoundedRectSliderTrackShape(),
                      tickMarkShape: SliderTickMarkShape.noTickMark,
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: Slider(
                      value: widget.value.clamp(widget.min, widget.max).toDouble(),
                      min: widget.min,
                      max: widget.max,
                      divisions: widget.divisions,
                      onChanged: onChanged,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Botão de vidro retangular (`.btn`): Fechar / Meia / Abrir.
class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: GestureDetector(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: PressScale(
            enabled: onTap != null,
            child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.glass2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x1AFFFFFF)),
            ),
            child: Text(label, style: AppText.sans(15, w: FontWeight.w500)),
          )),
        ),
      ),
      ),
    );
  }
}
