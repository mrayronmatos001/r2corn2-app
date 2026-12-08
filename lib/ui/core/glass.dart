import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Diz aos [Glass] de dentro se eles podem desfocar o fundo.
///
/// O desfoque (`BackdropFilter`) é uma das coisas mais caras de desenhar: cada um
/// copia e borra a tela atrás dele, e aqui ela tem um WebView 3D rodando. Quando o
/// fundo já é escuro e liso (painel inferior, folhas), borrar de novo não muda nada
/// que se veja, então esses lugares desligam o desfoque dos vidros de dentro.
class GlassScope extends InheritedWidget {
  const GlassScope({super.key, required this.blurEnabled, required super.child});
  final bool blurEnabled;

  /// Desliga o desfoque de tudo que estiver dentro de [child].
  static Widget off({required Widget child}) => GlassScope(blurEnabled: false, child: child);

  static bool allowed(BuildContext context) => context.dependOnInheritedWidgetOfExactType<GlassScope>()?.blurEnabled ?? true;

  @override
  bool updateShouldNotify(GlassScope old) => blurEnabled != old.blurEnabled;
}

/// Vidro fosco: desfoca o que está atrás e põe uma película translúcida por cima.
/// É o equivalente ao `backdrop-filter: blur(...)` + `background: rgba(...)` do CSS.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 18,
    this.blur = 16,
    this.color = AppColors.rowGlass,
    this.borderColor = AppColors.lineSoft,
    this.padding,
    this.shape = BoxShape.rectangle,
    this.borderRadius,
    this.gradient,
    this.shadows,
  });

  final Widget child;
  final double radius;
  final double blur;
  final Color color;
  final Color borderColor;
  final EdgeInsetsGeometry? padding;
  final BoxShape shape;
  final BorderRadius? borderRadius;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final br = shape == BoxShape.circle ? null : (borderRadius ?? BorderRadius.circular(radius));
    final deco = BoxDecoration(
      color: gradient == null ? color : null,
      gradient: gradient,
      shape: shape,
      borderRadius: br,
      border: Border.all(color: borderColor),
      boxShadow: shadows,
    );
    // Sem desfoque (blur 0, ou dentro de um GlassScope.off, ou dentro de outro vidro
    // que já desfoca): só a película translúcida, que é bem mais barata.
    final canBlur = blur > 0 && GlassScope.allowed(context);
    final inner = padding == null ? child : Padding(padding: padding!, child: child);
    final content = DecoratedBox(
      decoration: deco,
      child: canBlur ? GlassScope.off(child: inner) : inner,
    );
    if (!canBlur) return content;
    final blurred = BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: content);
    if (shape == BoxShape.circle) return ClipOval(child: blurred);
    return ClipRRect(borderRadius: br!, child: blurred);
  }
}
