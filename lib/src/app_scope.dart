import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth.dart';
import 'settings.dart';

/// Rend le client API, l'auth et les réglages accessibles à toutes les routes.
/// Doit envelopper `MaterialApp` : les routes poussées ne sont pas descendantes
/// de `home`, seulement du Navigator.
class AppScope extends InheritedNotifier<AppSettings> {
  const AppScope({
    super.key,
    required this.api,
    required this.auth,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  final DeviantArtApi api;
  final AuthController auth;

  AppSettings get settings => notifier!;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope est absent de l’arbre de widgets.');
    return scope!;
  }
}
