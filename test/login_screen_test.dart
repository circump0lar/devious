import 'package:devious/src/api.dart';
import 'package:devious/src/app_scope.dart';
import 'package:devious/src/auth.dart';
import 'package:devious/src/screens/login_screen.dart';
import 'package:devious/src/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('l’écran de connexion se rend et bloque sans client id', (tester) async {
    final api = DeviantArtApi();
    final auth = AuthController(api: api);
    addTearDown(() {
      auth.dispose();
      api.dispose();
    });

    await tester.pumpWidget(
      AppScope(
        api: api,
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(null, brightness: Brightness.light),
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Devious'), findsOneWidget);
    expect(auth.isConfigured, isFalse);

    // Sans --dart-define, le bouton doit rester inactif et l'aide s'afficher.
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.textContaining('aucun client id', findRichText: true), findsNothing);
    expect(find.textContaining('Aucun client id', findRichText: true), findsOneWidget);
  });
}
