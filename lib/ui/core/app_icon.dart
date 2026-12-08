import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'icon_paths.dart';

/// Ícone do app: o mesmo SVG (traço 1,8, pontas arredondadas, grade 24x24) usado na web.
class AppIcon extends StatelessWidget {
  const AppIcon(this.name, {super.key, this.size = 22, this.color = Colors.white, this.stroke = 1.8});

  final String name;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final inner = appIconPaths[name] ?? appIconPaths['leaf']!;
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
        'stroke="#FFFFFF" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">$inner</svg>';
    return SvgPicture.string(
      svg,
      width: size,
      height: size,
      // colorFilter pinta o traço branco com a cor pedida (equivale ao currentColor do CSS).
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
