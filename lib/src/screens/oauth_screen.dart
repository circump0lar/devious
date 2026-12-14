import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../app_scope.dart';
import '../auth.dart';
import '../i18n.dart';

/// Connexion DeviantArt dans une WebView interne : pas de Custom Tab, pas de
/// navigateur externe. Les cookies d'authentification sont copiés dans le
/// stockage chiffré avant que la WebView et son cache ne soient effacés.
class OAuthScreen extends StatefulWidget {
  const OAuthScreen({super.key, required this.request});

  final AuthorizeRequest request;

  @override
  State<OAuthScreen> createState() => _OAuthScreenState();
}

class _OAuthScreenState extends State<OAuthScreen> {
  late final WebViewController _controller;
  static const _sessionCookieNames = {
    'auth',
    'auth_secure',
    'userinfo',
    'user_session',
  };

  int _progress = 0;
  bool _finishing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null && uri.scheme == 'devious') {
              _finish(uri);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onUrlChange: (change) {
            final uri = change.url == null ? null : Uri.tryParse(change.url!);
            if (uri != null && uri.scheme == 'devious') _finish(uri);
          },
          onWebResourceError: (error) {
            // La redirection devious:// remonte aussi comme erreur de schéma :
            // on ne l'affiche que si aucune redirection n'a été captée.
            if (error.isForMainFrame != true || _finishing || _error != null) {
              return;
            }
            final uri = Uri.tryParse(error.url ?? '');
            if (uri != null && uri.scheme == 'devious') return;
            if (!mounted) return;
            setState(() => _error = error.description);
          },
        ),
      )
      ..loadRequest(widget.request.url);
  }

  @override
  void dispose() {
    _wipe();
    super.dispose();
  }

  Future<void> _finish(Uri callback) async {
    if (_finishing) return;
    _finishing = true;
    final scope = AppScope.of(context);
    final navigator = Navigator.of(context);
    if (mounted) setState(() => _error = null);

    try {
      await scope.auth.finishSignIn(callback, request: widget.request);
      await scope.auth.saveWebSession(await _webSessionCookies());
      await _wipe();
      if (!mounted) return;
      navigator.pop(true);
    } on Exception catch (error) {
      await _wipe();
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _finishing = false;
      });
    }
  }

  /// Cookies HttpOnly de la session DeviantArt, lisibles uniquement via le
  /// CookieManager natif de la WebView. On ne garde que ceux de connexion.
  Future<String> _webSessionCookies() async {
    final manager = WebViewCookieManager();
    final found = <String, String>{};
    for (final url in const [
      'https://www.deviantart.com/',
      'https://deviantart.com/',
    ]) {
      try {
        for (final cookie in await manager.getCookies(domain: Uri.parse(url))) {
          if (!_sessionCookieNames.contains(cookie.name)) continue;
          if (cookie.value.isEmpty) continue;
          found.putIfAbsent(cookie.name, () => cookie.value);
        }
      } on Exception {
        // Un CookieManager indisponible ne doit pas annuler la connexion.
      }
    }
    return found.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
  }

  Future<void> _wipe() async {
    try {
      await WebViewCookieManager().clearCookies();
    } on Exception {
      // Aucun cookie à effacer : rien à faire.
    }
    try {
      await _controller.clearCache();
      await _controller.clearLocalStorage();
    } on Exception {
      // Cache déjà absent ou WebView détruite.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('auth.webviewTitle')),
        bottom: _progress > 0 && _progress < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(value: _progress / 100),
              )
            : null,
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              leading: const Icon(Icons.error_outline),
              content: Text(_error!),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(context.t('action.close')),
                ),
              ],
            ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                WebViewWidget(controller: _controller),
                if (_finishing)
                  ColoredBox(
                    color: Colors.black26,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
