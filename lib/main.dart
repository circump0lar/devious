import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'src/api.dart';
import 'src/app_scope.dart';
import 'src/auth.dart';
import 'src/screens/home_shell.dart';
import 'src/screens/login_screen.dart';
import 'src/theme.dart';

void main() {
  runApp(const DeviousApp());
}

class DeviousApp extends StatefulWidget {
  const DeviousApp({super.key});

  @override
  State<DeviousApp> createState() => _DeviousAppState();
}

class _DeviousAppState extends State<DeviousApp> {
  late final DeviantArtApi _api = DeviantArtApi();
  late final AuthController _auth = AuthController(api: _api);

  @override
  void initState() {
    super.initState();
    _auth.restore();
  }

  @override
  void dispose() {
    _auth.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: _api,
      auth: _auth,
      child: DynamicColorBuilder(
        builder: (lightDynamic, darkDynamic) {
          return MaterialApp(
            title: 'Devious',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(lightDynamic, brightness: Brightness.light),
            darkTheme: buildTheme(darkDynamic, brightness: Brightness.dark),
            themeMode: ThemeMode.system,
            home: ListenableBuilder(
              listenable: _auth,
              builder: (context, _) {
                switch (_auth.status) {
                  case AuthStatus.loading:
                    return const SplashScreen();
                  case AuthStatus.signedOut:
                    return const LoginScreen();
                  case AuthStatus.signedIn:
                    return const HomeShell();
                }
              },
            ),
          );
        },
      ),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Devious', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
