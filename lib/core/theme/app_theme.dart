import 'dart:math';

import 'package:flutter/material.dart';

import '../../features/users/models/mood.dart';

/// Couleurs de l'application. À lire avec `context.colors`.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.light,
    required this.base,
    required this.deep,
    required this.edge,
    required this.card,
    required this.cardMuted,
    required this.border,
    required this.ink,
    required this.inkMuted,
    required this.accent,
  });

  /// Mélange des couleurs de plusieurs moods, ou le beige doré sans mood.
  ///
  /// Le fond passe d'une teinte à l'autre ; textes et cartes utilisent la
  /// teinte moyenne.
  factory AppPalette.blend(Iterable<Mood> moods) {
    if (moods.isEmpty) return gold;
    final hues = [for (final mood in moods) mood.hue];

    // Moyenne sur le cercle des teintes : 350° et 10° donnent 0°, pas 180°.
    var x = 0.0, y = 0.0;
    for (final hue in hues) {
      x += cos(hue * pi / 180);
      y += sin(hue * pi / 180);
    }
    final opposed = sqrt(x * x + y * y) < 0.1 * hues.length;
    final mean = opposed ? hues.first : (atan2(y, x) * 180 / pi) % 360;

    Color tone(double hue, double saturation, double lightness) =>
        HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();

    // [t] va de 0, au centre du dégradé, à 1, sur les bords.
    Color stop(double t, double saturation, double lightness) {
      final position = t * (hues.length - 1);
      final index = position.floor();
      final next = min(index + 1, hues.length - 1);
      var color = Color.lerp(
        tone(hues[index], saturation, lightness),
        tone(hues[next], saturation, lightness),
        position - index,
      )!;
      // Le bleu et le violet paraissent plus sombres que les autres teintes :
      // on les éclaircit pour que les textes restent lisibles.
      while (color.computeLuminance() < 0.42) {
        color = Color.lerp(color, Colors.white, 0.05)!;
      }
      return color;
    }

    return AppPalette(
      light: stop(0, 0.55, 0.87),
      base: stop(1 / 3, 0.52, 0.82),
      deep: stop(2 / 3, 0.50, 0.77),
      edge: stop(1, 0.48, 0.72),
      card: tone(mean, 0.60, 0.975),
      cardMuted: tone(mean, 0.50, 0.92),
      border: tone(mean, 0.35, 0.76),
      ink: tone(mean, 0.45, 0.13),
      inkMuted: tone(mean, 0.35, 0.18),
      accent: tone(mean, 0.60, 0.16),
    );
  }

  static const gold = AppPalette(
    light: Color(0xFFEBE0A6),
    base: Color(0xFFDFD29B),
    deep: Color(0xFFD0BC89),
    edge: Color(0xFFC2AE7B),
    card: Color(0xFFFCF8EC),
    cardMuted: Color(0xFFF1E8CB),
    border: Color(0xFFD9CA9C),
    ink: Color(0xFF3B2A1A),
    inkMuted: Color(0xFF4A3823),
    accent: Color(0xFF5A320E),
  );

  final Color light;
  final Color base;
  final Color deep;
  final Color edge;
  final Color card;
  final Color cardMuted;
  final Color border;

  /// Textes, icônes et boutons principaux.
  final Color ink;
  final Color inkMuted;
  final Color accent;

  Gradient get background => RadialGradient(
    radius: 1.1,
    colors: [light, base, deep, edge],
    stops: const [0, 0.35, 0.7, 1],
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      light: mix(light, other.light),
      base: mix(base, other.base),
      deep: mix(deep, other.deep),
      edge: mix(edge, other.edge),
      card: mix(card, other.card),
      cardMuted: mix(cardMuted, other.cardMuted),
      border: mix(border, other.border),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      accent: mix(accent, other.accent),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.gold;
}

/// Couleurs d'erreur, identiques dans tous les thèmes.
abstract final class AppColors {
  static const error = Color(0xFF8E2F1F);
  static const errorSurface = Color(0xFFF8E1D6);
}

abstract final class AppTheme {
  static ThemeData of(AppPalette palette) {
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.edge,
      primary: palette.ink,
      onPrimary: palette.card,
      surface: palette.card,
      onSurface: palette.ink,
      error: AppColors.error,
      outline: palette.border,
      outlineVariant: palette.border,
      secondaryContainer: palette.cardMuted,
      onSecondaryContainer: palette.ink,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      extensions: [palette],
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.base,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: palette.ink,
        displayColor: palette.ink,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          backgroundColor: palette.card,
          foregroundColor: palette.ink,
          side: BorderSide(color: palette.border),
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: palette.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        prefixIconColor: palette.inkMuted,
        suffixIconColor: palette.inkMuted,
        errorMaxLines: 3,
        helperMaxLines: 2,
        helperStyle: TextStyle(color: palette.inkMuted),
        border: border(palette.border),
        enabledBorder: border(palette.border),
        focusedBorder: border(palette.ink, 1.5),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 1.5),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        indicatorColor: palette.base,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12, color: palette.ink),
        ),
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: palette.ink)),
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.ink,
        foregroundColor: palette.card,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
      ),
    );
  }
}
