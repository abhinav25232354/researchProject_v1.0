import 'package:flutter/material.dart';

class EditorialColors {
  static bool isDarkMode = false;

  static Color get paper =>
      isDarkMode ? const Color(0xFF11161B) : const Color(0xFFFBF9F5);
  static Color get limestone =>
      isDarkMode ? const Color(0xFF1A222A) : const Color(0xFFF3EFE6);
  static Color get card =>
      isDarkMode ? const Color(0xFF202A33) : const Color(0xFFFFFFFF);
  static Color get ink =>
      isDarkMode ? const Color(0xFFF1F4F8) : const Color(0xFF1C1917);
  static Color get inkMuted =>
      isDarkMode ? const Color(0xFFB4C0CC) : const Color(0xFF57534E);
  static Color get hairline =>
      isDarkMode ? const Color(0xFF37434E) : const Color(0xFFE4DEC9);
  static Color get lapis =>
      isDarkMode ? const Color(0xFF3F5FAD) : const Color(0xFF1E3A8A);
  static Color get terracotta =>
      isDarkMode ? const Color(0xFFFFB49F) : const Color(0xFF9A3412);
  static Color get forest =>
      isDarkMode ? const Color(0xFF86D6A2) : const Color(0xFF14532D);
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
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _serifPrimary,
      fontFamilyFallback: _serifFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? EditorialColors.ink,
      height: height,
    );
  }

  static ThemeData buildLightTheme() => buildTheme(isDark: false);

  static ThemeData buildDarkTheme() => buildTheme(isDark: true);

  static ThemeData buildTheme({required bool isDark}) {
    EditorialColors.isDarkMode = isDark;
    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: EditorialColors.paper,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        surface: EditorialColors.card,
        primary: EditorialColors.lapis,
        onPrimary: isDark ? const Color(0xFF101A30) : Colors.white,
        secondary: EditorialColors.terracotta,
        onSecondary: isDark ? const Color(0xFF32140D) : Colors.white,
        error: EditorialColors.terracotta,
        onSurface: EditorialColors.ink,
        surfaceContainerHighest: EditorialColors.limestone,
        onSurfaceVariant: EditorialColors.inkMuted,
        outline: EditorialColors.hairline,
        primaryContainer:
            isDark ? const Color(0xFF233C72) : const Color(0xFFDCE5FA),
        onPrimaryContainer:
            isDark ? const Color(0xFFE8EEFF) : const Color(0xFF142A60),
        secondaryContainer:
            isDark ? const Color(0xFF563129) : const Color(0xFFF4DDD3),
        onSecondaryContainer:
            isDark ? const Color(0xFFFFE8E0) : const Color(0xFF542215),
        errorContainer:
            isDark ? const Color(0xFF5B2820) : const Color(0xFFF8DED8),
        onError: Colors.white,
        onErrorContainer:
            isDark ? const Color(0xFFFFE9E4) : const Color(0xFF512017),
        inverseSurface:
            isDark ? const Color(0xFFE6EAF0) : const Color(0xFF2D3135),
        onInverseSurface:
            isDark ? const Color(0xFF20262C) : const Color(0xFFF2F1ED),
        inversePrimary:
            isDark ? const Color(0xFF3458A4) : const Color(0xFFB9C9F3),
        shadow: Colors.black,
        scrim: Colors.black,
        surfaceTint: EditorialColors.lapis,
      ),
    );

    final sansTextTheme = base.textTheme.apply(
        bodyColor: EditorialColors.ink, displayColor: EditorialColors.ink);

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
          side: BorderSide(color: EditorialColors.hairline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: EditorialColors.paper,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: EditorialColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: EditorialColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: EditorialColors.lapis, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  static TextStyle proseStyle({
    double fontSize = 15,
    FontStyle fontStyle = FontStyle.normal,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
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
      color: color ?? EditorialColors.ink,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
    );
  }

  static TextStyle monoStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: _monoPrimary,
      fontFamilyFallback: _monoFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? EditorialColors.inkMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
