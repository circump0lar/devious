import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Pilote le masquage natif de l'aperçu dans le sélecteur d'applications.
///
/// Android 13+ sait désactiver la capture de l'aperçu sans bloquer les
/// captures d'écran (`setRecentsScreenshotEnabled`). En dessous, l'activité
/// recouvre son contenu d'un panneau neutre dès la mise en pause.
class PrivacyController {
  PrivacyController._();

  static const _channel = MethodChannel('devious/privacy');

  static Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setPrivacyMode', enabled);
    } on MissingPluginException {
      // Plateforme sans implémentation (tests, bureau) : sans effet.
    } on PlatformException {
      // Le masque Flutter reste actif même si le canal natif échoue.
    }
  }
}

/// Recouvre l'interface dès que l'app quitte le premier plan, pour que la
/// vignette du sélecteur d'apps ne montre jamais le contenu.
class PrivacyShield extends StatefulWidget {
  const PrivacyShield({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  State<PrivacyShield> createState() => _PrivacyShieldState();
}

class _PrivacyShieldState extends State<PrivacyShield>
    with WidgetsBindingObserver {
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final covered = widget.enabled && state != AppLifecycleState.resumed;
    if (covered != _covered && mounted) {
      setState(() => _covered = covered);
    }
  }

  @override
  void didUpdateWidget(covariant PrivacyShield oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _covered) {
      setState(() => _covered = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_covered)
          const ColoredBox(
            color: Color(0xFF0E110F),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: Color(0xFF05CC47),
                    child: Text(
                      'd',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Devious',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
