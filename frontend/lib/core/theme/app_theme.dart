import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _forest = Color(0xFF245B45);
  static const _ink = Color(0xFF1E3029);
  static const _canvas = Color(0xFFF5F7F2);

  static final light = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _forest,
      brightness: Brightness.light,
      surface: _canvas,
    ),
    scaffoldBackgroundColor: _canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: _canvas,
      foregroundColor: _ink,
      centerTitle: false,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFFE5EBE4)),
      ),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: _ink,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
      ),
      bodyLarge: TextStyle(color: Color(0xFF53635B), height: 1.6),
      labelLarge: TextStyle(fontWeight: FontWeight.w600),
    ),
  );
}
