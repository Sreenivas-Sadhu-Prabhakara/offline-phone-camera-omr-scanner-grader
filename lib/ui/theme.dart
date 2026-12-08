import 'package:flutter/material.dart';

/// Built for a teacher holding a phone over a stack of sheets: large type,
/// large tap targets, colours that mean one thing each.
class AppTheme {
  AppTheme._();

  static const Color accent = Color(0xFF4338CA);
  static const Color correctInk = Color(0xFF15803D);
  static const Color wrongInk = Color(0xFFB42318);
  static const Color reviewInk = Color(0xFFB45309);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }
}
