import 'package:flutter/material.dart';

class EditorialColors {
  static const Color paper = Color(0xFFFBF9F5);
  static const Color limestone = Color(0xFFF3EFE6);
  static const Color card = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF1C1917);
  static const Color inkMuted = Color(0xFF57534E);
  static const Color hairline = Color(0xFFE4DEC9);
  static const Color lapis = Color(0xFF1E3A8A);
  static const Color terracotta = Color(0xFF9A3412);
  static const Color forest = Color(0xFF14532D);
}

class EditorialTheme {
  static const String _serifPrimary = 'Georgia';
  static const List<String> _serifFallback = [
    'Noto Serif',
    'Times New Roman',
    'serif',
  ];
  static const String _monoPrimary = 'monospace';
  static const List<String> _monoFallback = [
    'Menlo',
    'Consolas',
    'DejaVu Sans Mono',
    'Courier New',
  ];

  static TextStyle displayStyle({
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w600,
    Color color = EditorialColors.ink,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _serifPrimary,
      fontFamilyFallback: _serifFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  static ThemeData buildLightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: EditorialColors.paper,
      colorScheme: const ColorScheme.light(
        surface: EditorialColors.card,
        primary: EditorialColors.lapis,
        onPrimary: Colors.white,
        secondary: EditorialColors.terracotta,
        onSecondary: Colors.white,
        error: EditorialColors.terracotta,
        onSurface: EditorialColors.ink,
        outline: EditorialColors.hairline,
      ),
    );

    final sansTextTheme = base.textTheme
        .apply(bodyColor: EditorialColors.ink, displayColor: EditorialColors.ink);

    return base.copyWith(
      textTheme: sansTextTheme.copyWith(
        headlineMedium: displayStyle(
          fontSize: 28,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
        headlineSmall: displayStyle(
          fontSize: 22,
          fontWeight: FontWeight.w500,
          height: 1.25,
        ),
        titleLarge: displayStyle(
          fontSize: 19,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerColor: EditorialColors.hairline,
      appBarTheme: AppBarTheme(
        backgroundColor: EditorialColors.paper,
        foregroundColor: EditorialColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: displayStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: EditorialColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: EditorialColors.hairline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: EditorialColors.paper,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: EditorialColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: EditorialColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: EditorialColors.lapis, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  static TextStyle proseStyle({
    double fontSize = 15,
    FontStyle fontStyle = FontStyle.normal,
    FontWeight fontWeight = FontWeight.w400,
    Color color = EditorialColors.ink,
    double height = 1.7,
    TextDecoration? decoration,
    Color? decorationColor,
  }) {
    return TextStyle(
      fontFamily: _serifPrimary,
      fontFamilyFallback: _serifFallback,
      fontSize: fontSize,
      fontStyle: fontStyle,
      fontWeight: fontWeight,
      color: color,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
    );
  }

  static TextStyle monoStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color color = EditorialColors.inkMuted,
  }) {
    return TextStyle(
      fontFamily: _monoPrimary,
      fontFamilyFallback: _monoFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
