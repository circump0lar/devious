import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'src/api.dart';
import 'src/app_scope.dart';
import 'src/auth.dart';
import 'src/i18n.dart';
import 'src/screens/home_shell.dart';
import 'src/screens/login_screen.dart';
import 'src/settings.dart';
import 'src/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  runApp(DeviousApp(settings: settings));
}

class DeviousApp extends StatefulWidget {
  const DeviousApp({super.key, required this.settings});

  final AppSettings settings;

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

  ThemeMode get _mode {
    switch (widget.settings.themeMode) {
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
        return ThemeMode.dark;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;

    return AppScope(
      api: _api,
      auth: _auth,
      settings: settings,
      child: ListenableBuilder(
        listenable: Listenable.merge([settings, _auth]),
        builder: (context, _) {
          return L10nScope(
            l10n: L10n(settings.language),
            child: DynamicColorBuilder(
              builder: (lightDynamic, darkDynamic) {
                final seed = Color(settings.seedColor);
                return MaterialApp(
                  title: 'Devious',
                  debugShowCheckedModeBanner: false,
                  locale: Locale(settings.language),
                  theme: buildTheme(
                    lightDynamic,
                    brightness: Brightness.light,
                    seed: seed,
                    useDynamic: settings.dynamicColor,
                  ),
                  darkTheme: buildTheme(
                    darkDynamic,
                    brightness: Brightness.dark,
                    seed: seed,
                    useDynamic: settings.dynamicColor,
                  ),
                  themeMode: _mode,
                  home: switch (_auth.status) {
                    AuthStatus.loading => const SplashScreen(),
                    AuthStatus.signedOut => const LoginScreen(),
                    AuthStatus.signedIn => const HomeShell(),
                  },
                );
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
