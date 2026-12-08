import 'package:material_ui/material_ui.dart';

/// Vert DeviantArt, utilisé seulement quand le système ne fournit pas de
/// couleurs dynamiques ou quand l'utilisateur les désactive.
const seedColor = Color(0xFF05CC47);

ThemeData buildTheme(
  ColorScheme? dynamicScheme, {
  required Brightness brightness,
  Color? seed,
  bool useDynamic = true,
  bool amoled = false,
}) {
  var scheme = (useDynamic ? dynamicScheme : null) ??
      ColorScheme.fromSeed(
        seedColor: seed ?? seedColor,
        brightness: brightness,
      );

  // AMOLED : le noir pur évite d'allumer les pixels des dalles OLED, mais
  // seulement quand l'app est réellement en thème sombre.
  if (amoled && brightness == Brightness.dark) {
    scheme = scheme.copyWith(
      surface: Colors.black,
      surfaceDim: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: const Color(0xFF070707),
      surfaceContainer: const Color(0xFF0B0B0B),
      surfaceContainerHigh: const Color(0xFF101010),
      surfaceContainerHighest: const Color(0xFF171717),
    );
  }

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: amoled ? Colors.transparent : scheme.surfaceTint,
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
