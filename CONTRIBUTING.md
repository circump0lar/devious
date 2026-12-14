# Contribuer à Devious

Client Android non officiel pour DeviantArt, écrit en Flutter (Dart 3.14 /
Flutter 3.50, Material 3). Ce document résume les conventions à respecter pour
qu'une contribution s'intègre proprement.

## Environnement

Depuis la 3.47, la bibliothèque Material ne vient plus du SDK Flutter : on
importe **`package:material_ui/material_ui.dart`**, jamais
`package:flutter/material.dart` (conservé seulement comme shim déprécié). Les
deux définissent des types `ColorScheme` / `ThemeData` distincts : ne jamais
mélanger les imports dans un même fichier. `dynamic_color` 2.x dépend de
`material_ui`, donc `DynamicColorBuilder` fonctionne sans adaptation.

## Commandes

```bash
flutter pub get
flutter analyze        # les avertissements sont traités comme des erreurs
flutter test
flutter run --dart-define=DEVIANTART_CLIENT_ID=<client_id>
flutter build apk --release --dart-define=DEVIANTART_CLIENT_ID=<client_id>
```

La CI (`.github/workflows/android.yml`) exécute `flutter analyze`,
`flutter test`, puis construit l'APK signé.

## Organisation du code

- `lib/main.dart` — coquille de l'app et thème (dynamic color + repli seed).
- `lib/src/app_scope.dart` — `InheritedWidget` exposant le client API et l'auth.
- `lib/src/api.dart` — client DeviantArt `/api/v1/oauth2`.
- `lib/src/auth.dart` — OAuth 2.1 PKCE, refresh, stockage des jetons
  (`flutter_secure_storage`).
- `lib/src/pkce.dart` — verifier / challenge (tests alignés sur la RFC 7636).
- `lib/src/media.dart` — résolution des URLs d'image (objet `media` + replis
  legacy).
- `lib/src/screens/`, `lib/src/widgets/` — interface.

## Règles

- **Aucun secret** : le client OAuth est un client *public* (PKCE seul). Le
  client id est injecté à la compilation avec `--dart-define`, jamais commité.
- La logique pure (`pkce`, `media`, `format`, `stack`) reste libre de tout
  widget Flutter pour demeurer testable avec `flutter test`.
- `android/` est versionné et provient de `flutter create` : préférer modifier
  `AndroidManifest.xml` plutôt que réécrire les fichiers Gradle à la main.
- Toute correction de comportement mérite un test dans `test/`.

## Commits et pull requests

- Un commit = un changement cohérent, avec un message à l'impératif qui
  explique le *pourquoi* (le diff montre déjà le *quoi*).
- Les tags `v*` déclenchent la publication d'une release GitHub avec l'APK.
- Merci de lancer `flutter analyze` et `flutter test` avant d'ouvrir une PR.
