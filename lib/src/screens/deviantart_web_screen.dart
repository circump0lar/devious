import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../app_scope.dart';
import '../i18n.dart';

/// Dernier recours pour une page DeviantArt sans écran natif (journal,
/// recherche…). La page reste dans l'app, jamais dans le navigateur.
class DeviantArtWebScreen extends StatefulWidget {
  const DeviantArtWebScreen({super.key, required this.url});

  final Uri url;

  @override
  State<DeviantArtWebScreen> createState() => _DeviantArtWebScreenState();
}

class _DeviantArtWebScreenState extends State<DeviantArtWebScreen> {
  late final WebViewController _controller;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      );
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    if (!mounted) return;
    final cookies = await AppScope.of(context).auth.webSessionCookies();
    if (cookies != null) {
      final manager = WebViewCookieManager();
      for (final pair in cookies.split('; ')) {
        final separator = pair.indexOf('=');
        if (separator <= 0) continue;
        try {
          await manager.setCookie(
            WebViewCookie(
              name: pair.substring(0, separator),
              value: pair.substring(separator + 1),
              domain: 'www.deviantart.com',
              path: '/',
            ),
          );
        } on Exception {
          // La page reste consultable même sans ce cookie.
        }
      }
    }
    if (!mounted) return;
    await _controller.loadRequest(widget.url);
  }

  @override
  void dispose() {
    unawaited(WebViewCookieManager().clearCookies());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('app.name'))),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
