import 'package:material_ui/material_ui.dart';

/// Vert DeviantArt, utilisé seulement quand le système ne fournit pas de
/// couleurs dynamiques ou quand l'utilisateur les désactive.
const seedColor = Color(0xFF05CC47);

ThemeData buildTheme(
  ColorScheme? dynamicScheme, {
  required Brightness brightness,
  Color? seed,
  bool useDynamic = true,
}) {
  final scheme = (useDynamic ? dynamicScheme : null) ??
      ColorScheme.fromSeed(
        seedColor: seed ?? seedColor,
        brightness: brightness,
      );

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
    listTileTheme: const ListTileThemeData(
      leadingAndTrailingTextStyle: TextStyle(fontSize: 12),
    ),
    chipTheme: const ChipThemeData(showCheckmark: false),
  );
}
