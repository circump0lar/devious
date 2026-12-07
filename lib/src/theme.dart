import 'package:material_ui/material_ui.dart';

/// Vert DeviantArt, utilisé seulement quand le système ne fournit pas de
/// couleurs dynamiques (Android < 12, desktop, web).
const seedColor = Color(0xFF05CC47);

ThemeData buildTheme(ColorScheme? dynamicScheme, {required Brightness brightness}) {
  final scheme = dynamicScheme ??
      ColorScheme.fromSeed(seedColor: seedColor, brightness: brightness);

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: scheme.surfaceTint,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerLow,
    ),
  );
}
