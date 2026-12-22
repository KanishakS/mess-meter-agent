import 'package:flutter/material.dart';

/// Upgraded "Warm Alabaster & Forest Emerald" editorial design tokens.
/// Features rich layered emerald gradients, soft ambient warm shadows,
/// tactile rounded geometry, and strict tabular-nums readability.
class MessColors {
  const MessColors._();

  static const Color canvas = Color(0xFFF5F1E8);
  static const Color canvasDeep = Color(0xFFECE6D8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFEDE7DA);
  static const Color border = Color(0xFFE3DAC9);

  static const Color emeraldDeep = Color(0xFF0A2E27);
  static const Color emerald = Color(0xFF0F3D34);
  static const Color emeraldSoft = Color(0xFF175548);
  static const Color emeraldBright = Color(0xFF207360);
  static const Color emeraldTint = Color(0xFFE3F0EB);
  static const Color mintGlow = Color(0xFF7CF2A5);

  static const Color terracotta = Color(0xFFC84B1D);
  static const Color terracottaBright = Color(0xFFDE5B2A);
  static const Color terracottaTint = Color(0xFFFDECE5);

  static const Color herb = Color(0xFF15803D);
  static const Color herbTint = Color(0xFFE4F5EA);

  static const Color amber = Color(0xFFB45309);
  static const Color amberTint = Color(0xFFFEF2D7);

  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerTint = Color(0xFFFEE7E7);

  static const Color ink = Color(0xFF111F1C);
  static const Color inkMuted = Color(0xFF56645F);
  static const Color inkOnEmerald = Color(0xFFF8F6F1);
  static const Color inkOnEmeraldMuted = Color(0xFFB9D0C9);

  static const LinearGradient emeraldHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[emeraldDeep, emerald, emeraldSoft],
    stops: <double>[0.0, 0.55, 1.0],
  );

  static const LinearGradient terracottaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[terracotta, terracottaBright],
  );

  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A111F1C),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x05111F1C),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> heroShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x280F3D34),
      blurRadius: 28,
      offset: Offset(0, 14),
    ),
    BoxShadow(
      color: Color(0x100F3D34),
      blurRadius: 6,
      offset: Offset(0, 3),
    ),
  ];
}

class AppTheme {
  const AppTheme._();

  static const Duration fastMotion = Duration(milliseconds: 220);
  static const double minPrimaryButtonHeight = 58.0;

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: MessColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: MessColors.emerald,
        onPrimary: MessColors.inkOnEmerald,
        secondary: MessColors.terracotta,
        onSecondary: Colors.white,
        surface: MessColors.surface,
        onSurface: MessColors.ink,
        error: MessColors.danger,
        onError: Colors.white,
        outline: MessColors.border,
      ),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: MessColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: MessColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: MessColors.border),
        ),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        trackHeight: 7,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      ),
      textTheme: base.textTheme.copyWith(
        headlineMedium: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          color: MessColors.ink,
          height: 1.12,
        ),
        titleLarge: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: MessColors.ink,
        ),
        titleMedium: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: MessColors.ink,
        ),
        bodyMedium: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: MessColors.ink,
          height: 1.4,
        ),
        bodySmall: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: MessColors.inkMuted,
          height: 1.35,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(minPrimaryButtonHeight),
          backgroundColor: MessColors.emerald,
          foregroundColor: MessColors.inkOnEmerald,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(minPrimaryButtonHeight),
          foregroundColor: MessColors.emerald,
          backgroundColor: MessColors.surface,
          side: const BorderSide(color: MessColors.border, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
