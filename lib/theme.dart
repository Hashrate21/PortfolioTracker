import 'package:flutter/material.dart';

class AppColors {
  static const background = Color(0xFF0B0B0B);
  static const panel = Color(0xFF141414);
  static const card = Color(0xFF171717);
  static const cardAlt = Color(0xFF1C1C1C);
  static const border = Color(0xFF2A2A2A);
  static const totalBand = Color(0xFF242424);
  static const totalRule = Color(0xFF5A5A5A);
  static const text = Color(0xFFF3F3F3);
  static const muted = Color(0xFF8D8D8D);
  static const faint = Color(0xFF6A6A6A);
  static const gain = Color(0xFF7DCEA0);
  static const loss = Color(0xFFE08A8A);
  static const outflow = Color(0xFFE0A36A);
  static const white = Color(0xFFF5F5F5);
}

const tabularFigures = [FontFeature.tabularFigures()];

ThemeData buildAppTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Segoe UI',
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.panel,
    dividerColor: AppColors.border,
    colorScheme: const ColorScheme.dark(
      surface: AppColors.panel,
      primary: AppColors.white,
      onPrimary: Colors.black,
      secondary: AppColors.gain,
      error: AppColors.loss,
      onSurface: AppColors.text,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.cardAlt,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      hintStyle: const TextStyle(color: AppColors.faint),
      labelStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.white),
      ),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}
