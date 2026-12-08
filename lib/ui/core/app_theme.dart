import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Cores e tamanhos copiados do CSS do protótipo web (variáveis `:root`).
/// Preto, branco e vidro; o azul só aparece em detalhes (ligado, ação, aba ativa).
class AppColors {
  static const background = Color(0xFF000000);
  static const text = Color(0xFFF5F5F6);
  static const muted = Color(0xFF8D8D96);
  static const glass = Color(0x0EFFFFFF); // rgba(255,255,255,.055)
  static const glass2 = Color(0x1AFFFFFF); // rgba(255,255,255,.1)
  static const line = Color(0x24FFFFFF); // rgba(255,255,255,.14)
  static const lineSoft = Color(0x14FFFFFF); // rgba(255,255,255,.08)
  static const blue = Color(0xFF2C6FE0);
  static const blue2 = Color(0xFF5B9BFF);
  static const warn = Color(0xFFFF6B6B);
  // Superfícies de vidro escuro usadas por linhas, cartões e chips.
  static const rowGlass = Color(0x8F101014); // rgba(16,16,20,.56)
  static const sheet = Color(0xF5121216); // rgba(18,18,22,.96)
}

/// Estilos de texto. DM Sans para texto, DM Mono para números e rótulos.
class AppText {
  static TextStyle sans(double size, {FontWeight w = FontWeight.w400, Color color = AppColors.text, double? height, double? spacing}) =>
      GoogleFonts.dmSans(fontSize: size, fontWeight: w, color: color, height: height, letterSpacing: spacing);

  static TextStyle mono(double size, {FontWeight w = FontWeight.w400, Color color = AppColors.text, double? spacing}) =>
      GoogleFonts.dmMono(fontSize: size, fontWeight: w, color: color, letterSpacing: spacing);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.blue,
      onPrimary: Colors.white,
      surface: AppColors.background,
      onSurface: AppColors.text,
      error: AppColors.warn,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(textTheme: GoogleFonts.dmSansTextTheme(base.textTheme).apply(bodyColor: AppColors.text, displayColor: AppColors.text));
}
