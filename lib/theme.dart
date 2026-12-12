import 'package:flutter/material.dart';

/// Palette FadePlay (reprend le thème sombre de la PWA).
class Fp {
  static const bg = Color(0xFF0E0E14);
  static const bgSoft = Color(0xFF181824);
  static const card = Color(0xFF1D1D2B);
  static const accent = Color(0xFF7C5CFF);
  static const accent2 = Color(0xFFFF5C9D);
  static const text = Color(0xFFECEBFF);
  static const dim = Color(0xFF9A99B5);
  static const line = Color(0xFF2A2A3C);

  static const grad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, accent2],
  );

  static ThemeData theme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        secondary: accent2,
        surface: card,
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: accent,
        thumbColor: accent,
        inactiveTrackColor: bgSoft,
      ),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
    );
  }
}
