import 'package:devious/src/api.dart';
import 'package:devious/src/app_scope.dart';
import 'package:devious/src/auth.dart';
import 'package:devious/src/i18n.dart';
import 'package:devious/src/screens/login_screen.dart';
import 'package:devious/src/settings.dart';
import 'package:devious/src/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('l’écran de connexion se rend et bloque sans client id', (tester) async {
    final api = DeviantArtApi();
    final auth = AuthController(api: api);
    final settings = await AppSettings.load();
    addTearDown(() {
      auth.dispose();
      api.dispose();
    });

    await tester.pumpWidget(
      AppScope(
        api: api,
        auth: auth,
        settings: settings,
        child: L10nScope(
          l10n: L10n(settings.language),
          child: MaterialApp(
            theme: buildTheme(null, brightness: Brightness.light),
            home: const LoginScreen(),
          ),
        ),
      ),
    );

    expect(find.text('Devious'), findsOneWidget);
    expect(auth.isConfigured, isFalse);

    // Sans --dart-define, le bouton doit rester inactif et l'aide s'afficher.
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.textContaining('Aucun client id', findRichText: true), findsOneWidget);
  });
}
