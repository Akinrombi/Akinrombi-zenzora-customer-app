import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  static const green = Color(0xFF0E9F6E);
  static const darkGreen = Color(0xFF065F46);
  static const mint = Color(0xFFE8FDF5);
  static const charcoal = Color(0xFF111827);
  static const muted = Color(0xFF9CA3AF);
  static const surfaceDark = Color(0xFF1F2937);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      brightness: brightness,
      primary: AppColors.green,
      secondary: AppColors.darkGreen,
      surface: isDark ? AppColors.charcoal : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? AppColors.charcoal : const Color(0xFFF8FAFC),
      fontFamily: 'Poppins',
      cardTheme: CardTheme(
        elevation: isDark ? 0 : 1,
        color: isDark ? AppColors.surfaceDark : Colors.white,
        shadowColor: Colors.black.withValues(alpha: .05),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.surfaceDark : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }
}
