import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF2B6CB0),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDCEBFF),
      onPrimaryContainer: Color(0xFF0A2E5C),
      secondary: Color(0xFF2B7A78),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFD4F3F0),
      onSecondaryContainer: Color(0xFF093836),
      tertiary: Color(0xFFB45309),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFFEF3C7),
      onTertiaryContainer: Color(0xFF451A03),
      error: Color(0xFFDC2626),
      onError: Colors.white,
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF7F1D1D),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF132238),
      surfaceContainerHighest: Color(0xFFE9EFF6),
      onSurfaceVariant: Color(0xFF52637A),
      outline: Color(0xFFCBD5E1),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF5F8FC),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF7AB8FF),
      onPrimary: Color(0xFF062A54),
      primaryContainer: Color(0xFF17457A),
      onPrimaryContainer: Color(0xFFDCEBFF),
      secondary: Color(0xFF6CD4CA),
      onSecondary: Color(0xFF073733),
      secondaryContainer: Color(0xFF154E49),
      onSecondaryContainer: Color(0xFFD4F3F0),
      tertiary: Color(0xFFFBBF24),
      onTertiary: Color(0xFF451A03),
      tertiaryContainer: Color(0xFF5C3409),
      onTertiaryContainer: Color(0xFFFEF3C7),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      errorContainer: Color(0xFF5C1B1B),
      onErrorContainer: Color(0xFFFEE2E2),
      surface: Color(0xFF162133),
      onSurface: Color(0xFFEAF1FA),
      surfaceContainerHighest: Color(0xFF223047),
      onSurfaceVariant: Color(0xFFA0B1C7),
      outline: Color(0xFF334155),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0E1624),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
