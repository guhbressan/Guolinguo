import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color ink = Color(0xFF172033);
  static const Color mutedInk = Color(0xFF667085);
  static const Color primary = Color(0xFF5B5CE2);
  static const Color primaryDark = Color(0xFF4143B8);
  static const Color accent = Color(0xFF19B394);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF3F0FF);
  static const Color backgroundTop = Color(0xFFECECFD);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFE05263);
  static const Color successBackground = Color(0xFFE8F8F3);
  static const Color streakBackground = Color(0xFFFFF7E8);
  static const Color streakMuted = Color(0xFFE9E1D4);
  static const Color outline = Color(0xFFD7D9F8);
  static const Color chipFill = Color(0xFFF0F0FD);
  static const Color fieldFill = Color(0xFFF7F7FD);
  static const Color progressTrack = Color(0xFFE8E9F5);
  static const Color cardBorder = Color(0xFFE3E5F4);
  static const Color errorBackground = Color(0xFFFFEEF1);
  static const Color errorInk = Color(0xFFB4384A);
}

abstract final class AppTheme {
  static const double radiusCard = 24;
  static const double radiusButton = 16;
  static const double radiusChip = 18;

  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x14001A4D),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ];

  static BoxDecoration get scaffoldGradient => const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.backgroundTop, AppColors.background],
          stops: [0, .5],
        ),
      );

  static BoxDecoration card({
    Color? color,
    Color? border,
    double radius = radiusCard,
    bool shadow = true,
  }) =>
      BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border == null ? null : Border.all(color: border),
        boxShadow: shadow ? cardShadow : null,
      );

  static ThemeData get light {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
      surface: AppColors.surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusChip),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusChip),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusChip),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w900,
          height: 1.15,
        ),
        titleLarge: TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: AppColors.ink, height: 1.45),
        bodyMedium: TextStyle(color: AppColors.mutedInk, height: 1.4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusButton),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          minimumSize: const Size(0, 52),
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusButton),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }
}
