import 'package:flutter/material.dart';

import '../domain/progress.dart';

/// The look of the app: a phone propped on a machine or held by an owner
/// walking the floor. Large type, large tap targets, colour that means one
/// thing each.
class AppTheme {
  AppTheme._();

  /// The one brand colour.
  static const Color accent = Color(0xFF1D4ED8);

  /// Nothing smaller than this is ever tapped.
  static const double tapTarget = 56;

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: 30,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 17),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 17),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide.none,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Stalled: a part nobody is working on, idle past the threshold.
  static Color stalledInk(ColorScheme s) => s.brightness == Brightness.dark
      ? const Color(0xFFFF8A80)
      : const Color(0xFFB42318);

  /// Running: being worked on now.
  static Color runningInk(ColorScheme s) => s.brightness == Brightness.dark
      ? const Color(0xFF7BDCA0)
      : const Color(0xFF15803D);

  /// Waiting but not yet stalled.
  static Color waitingInk(ColorScheme s) => s.brightness == Brightness.dark
      ? const Color(0xFFFFD48A)
      : const Color(0xFF9A5B00);

  static Color stateInk(JobState state, bool stalled, ColorScheme s) {
    if (stalled) return stalledInk(s);
    return switch (state) {
      JobState.running => runningInk(s),
      JobState.finished => s.onSurfaceVariant,
      _ => waitingInk(s),
    };
  }
}
