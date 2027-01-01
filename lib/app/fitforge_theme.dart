import 'package:flutter/material.dart';

import 'transitions.dart';

abstract final class FitForgeColors {
  // Calm obsidian slate architecture with layered elevation (Whoop / Bevel / Hevy inspired).
  static const background = Color(0xFF0A0E12);
  static const surface = Color(0xFF121820);
  static const surfaceStrong = Color(0xFF19222C);
  static const lime = Color(0xFFA6F556);
  static const mint = Color(0xFF5EEAD4);
  static const coral = Color(0xFFFF7A59);
  static const indigo = Color(0xFF818CF8);
  static const amber = Color(0xFFFBBF24);
  static const text = Color(0xFFF1F5F9);
  static const muted = Color(0xFF94A3B8);
  static const outline = Color(0xFF222D3A);
}

abstract final class FitForgeTheme {
  static ThemeData get dark {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: FitForgeColors.lime,
          brightness: Brightness.dark,
          surface: FitForgeColors.surface,
        ).copyWith(
          primary: FitForgeColors.lime,
          secondary: FitForgeColors.mint,
          tertiary: FitForgeColors.amber,
          onPrimary: const Color(0xFF101C04),
          onSecondary: const Color(0xFF041C1A),
          surface: FitForgeColors.surface,
          onSurface: FitForgeColors.text,
          outline: FitForgeColors.outline,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: FitForgeColors.background,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FitForgePageTransitionsBuilder(),
          TargetPlatform.iOS: FitForgePageTransitionsBuilder(),
          TargetPlatform.windows: FitForgePageTransitionsBuilder(),
          TargetPlatform.macOS: FitForgePageTransitionsBuilder(),
          TargetPlatform.linux: FitForgePageTransitionsBuilder(),
          TargetPlatform.fuchsia: FitForgePageTransitionsBuilder(),
        },
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: FitForgeColors.text,
        displayColor: FitForgeColors.text,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: FitForgeColors.background,
        foregroundColor: FitForgeColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: FitForgeColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: FitForgeColors.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: FitForgeColors.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: FitForgeColors.outline),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: FitForgeColors.surfaceStrong,
        side: const BorderSide(color: FitForgeColors.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FitForgeColors.surfaceStrong,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: FitForgeColors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: FitForgeColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: FitForgeColors.lime, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          side: const BorderSide(color: FitForgeColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FitForgeColors.lime,
        linearTrackColor: FitForgeColors.surfaceStrong,
        linearMinHeight: 7,
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      focusColor: FitForgeColors.lime,
      hoverColor: const Color(0x1EA6F556),
      splashColor: const Color(0x285EEAD4),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: FitForgeColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color(0xFF1D2D22),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: FitForgeColors.surface,
        indicatorColor: Color(0xFF1D2D22),
      ),
      dividerTheme: const DividerThemeData(color: FitForgeColors.outline),
    );
  }
}
