import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth.dart';

/// Rend le client API et le contrôleur d'auth accessibles à toutes les routes.
/// Doit envelopper `MaterialApp` : les routes poussées ne sont pas descendantes
/// de `home`, seulement du Navigator.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.auth,
    required super.child,
  });

  final DeviantArtApi api;
  final AuthController auth;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope est absent de l’arbre de widgets.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      api != oldWidget.api || auth != oldWidget.auth;
}
