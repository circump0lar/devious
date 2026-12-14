import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api.dart';
import 'models.dart';
import 'pkce.dart';

/// `client_id` public, injecté au build :
/// `flutter build apk --dart-define=DEVIANTART_CLIENT_ID=...`
const deviantArtClientId = String.fromEnvironment('DEVIANTART_CLIENT_ID');
const deviantArtRedirectUri = 'devious://oauth2redirect';
const _scopes = 'basic browse user collection message';
const _tokenEndpoint = 'https://www.deviantart.com/oauth2/token';
const _authorizeEndpoint = 'https://www.deviantart.com/oauth2/authorize';

enum AuthStatus { loading, signedOut, signedIn }

/// Une demande d'autorisation PKCE en cours. Le vérificateur reste en mémoire
/// jusqu'à l'échange du code : il ne doit jamais transiter par l'URL.
class AuthorizeRequest {
  const AuthorizeRequest({
    required this.url,
    required this.state,
    required this.verifier,
  });

  final Uri url;
  final String state;
  final String verifier;
}

class AuthException implements Exception {
  AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Abstraction du stockage des jetons : testable sans plugin natif.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'devious.tokens.v1';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

/// Cookies de session web (`auth`, `auth_secure`, `userinfo`) que DeviantArt
/// exige pour servir les fichiers supplémentaires aux comptes connectés.
/// Ils sont aussi sensibles que les jetons OAuth : même stockage chiffré.
abstract interface class WebSessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureWebSessionStore implements WebSessionStore {
  const SecureWebSessionStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'devious.web-session.v1';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

class _Tokens {
  _Tokens({
    required this.accessToken,
    this.refreshToken,
    this.expiresAt,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;

  Map<String, Object?> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt?.toIso8601String(),
      };

  static _Tokens? fromJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final accessToken = decoded['access_token'];
    if (accessToken is! String || accessToken.isEmpty) return null;
    final expiry = decoded['expires_at'];
    return _Tokens(
      accessToken: accessToken,
      refreshToken: decoded['refresh_token'] as String?,
      expiresAt: expiry is String ? DateTime.tryParse(expiry) : null,
    );
  }
}

class AuthController extends ChangeNotifier {
  AuthController({
    required this.api,
    TokenStore? store,
    WebSessionStore? webSessionStore,
    http.Client? httpClient,
  })  : _store = store ?? const SecureTokenStore(),
        _sessionStore = webSessionStore ?? const SecureWebSessionStore(),
        _http = httpClient ?? http.Client();

  final DeviantArtApi api;
  final TokenStore _store;
  final WebSessionStore _sessionStore;
  final http.Client _http;

  AuthStatus status = AuthStatus.loading;
  DeviationAuthor? user;
  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;

  bool get isConfigured => deviantArtClientId.isNotEmpty;

  DateTime? get expiresAt => _expiresAt;

  /// Restaure une session stockée et vérifie qu'elle est toujours valide.
  /// Notifie toujours à la fin : sans ça l'UI resterait sur l'écran de
  /// chargement au premier lancement (aucun jeton en base).
  Future<void> restore() async {
    try {
      // Un keystore lent ne doit jamais laisser l'app sur le splash.
      final raw = await _store.read().timeout(const Duration(seconds: 5));
      if (raw == null) {
        _setSignedOut();
        return;
      }

      final tokens = _Tokens.fromJson(raw);
      if (tokens == null) {
        _setSignedOut();
        return;
      }

      _apply(tokens);
      final current = await accessToken();
      user = await api.whoami(token: current);
      status = AuthStatus.signedIn;
    } on Exception {
      await _clear();
      status = AuthStatus.signedOut;
    } finally {
      notifyListeners();
    }
  }

  /// Prépare la page d'autorisation OAuth. La page est ensuite ouverte dans
  /// la WebView de l'app : aucun navigateur externe n'est sollicité, et la
  /// WebView est nettoyée après la connexion. Seuls les cookies de session
  /// nécessaires aux fichiers réservés aux membres sont conservés, chiffrés.
  AuthorizeRequest beginSignIn() {
    if (!isConfigured) {
      throw AuthException(
        'Aucun client id configuré. Rebuild avec --dart-define=DEVIANTART_CLIENT_ID=...',
      );
    }

    final verifier = createCodeVerifier();
    final challenge = codeChallenge(verifier);
    final requestState = createState();

    final url = Uri.parse(_authorizeEndpoint).replace(queryParameters: {
      'response_type': 'code',
      'client_id': deviantArtClientId,
      'redirect_uri': deviantArtRedirectUri,
      'scope': _scopes,
      'state': requestState,
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
    });

    return AuthorizeRequest(url: url, state: requestState, verifier: verifier);
  }

  /// Termine la connexion à partir de l'URL de redirection interceptée par la
  /// WebView (`devious://oauth2redirect?code=...`).
  Future<void> finishSignIn(
    Uri callback, {
    required AuthorizeRequest request,
  }) async {
    final params = callback.queryParameters;
    if (params['error'] != null) {
      throw AuthException(
        params['error_description'] ??
            'Autorisation refusée (${params['error']}).',
      );
    }
    if (params['state'] != request.state) {
      throw AuthException('Réponse inattendue : état OAuth invalide.');
    }
    final code = params['code'];
    if (code == null || code.isEmpty) {
      throw AuthException("DeviantArt n'a pas renvoyé de code d'autorisation.");
    }

    final tokens = await _postToken({
      'grant_type': 'authorization_code',
      'client_id': deviantArtClientId,
      'code': code,
      'code_verifier': request.verifier,
      'redirect_uri': deviantArtRedirectUri,
    });

    _apply(tokens);
    // Persiste avant l'appel réseau : si whoami échoue, la session survit
    // quand même au prochain lancement.
    await _persist();
    user = await api.whoami(token: tokens.accessToken);
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _clear();
    _setSignedOut();
    notifyListeners();
  }

  /// Conserve les cookies de la session web ouverte par la WebView de
  /// connexion. Ils débloquent les fichiers que l'API OAuth ne sert pas.
  Future<void> saveWebSession(String cookies) async {
    final value = cookies.trim();
    if (value.isEmpty) return;
    try {
      await _sessionStore.write(value);
    } on Exception {
      // Sans cookies, la pile restera limitée au premier fichier.
    }
  }

  Future<String?> webSessionCookies() async {
    try {
      final value = await _sessionStore.read();
      return value == null || value.trim().isEmpty ? null : value;
    } on Exception {
      return null;
    }
  }

  /// Jeton utilisable immédiatement, rafraîchi si nécessaire.
  Future<String> accessToken() async {
    final current = _accessToken;
    if (current == null) {
      throw AuthException('Connecte-toi pour continuer.');
    }

    final expiry = _expiresAt;
    final fresh = expiry == null || expiry.difference(DateTime.now()).inSeconds > 60;
    if (fresh) return current;

    final refresh = _refreshToken;
    if (refresh == null) {
      throw AuthException('Session expirée, reconnecte-toi.');
    }

    final tokens = await _postToken({
      'grant_type': 'refresh_token',
      'client_id': deviantArtClientId,
      'refresh_token': refresh,
    }, fallbackRefreshToken: refresh);

    _apply(tokens);
    await _persist();
    notifyListeners();
    return tokens.accessToken;
  }

  Future<_Tokens> _postToken(
    Map<String, String> body, {
    String? fallbackRefreshToken,
  }) async {
    final http.Response response;
    try {
      response = await _http.post(
        Uri.parse(_tokenEndpoint),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
          'User-Agent': userAgent,
        },
        body: body,
      );
    } on Exception {
      throw AuthException('Impossible de joindre DeviantArt.');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(
        "Réponse illisible du serveur d'authentification (${response.statusCode}).",
      );
    }
    if (decoded is! Map) {
      throw AuthException("Réponse inattendue du serveur d'authentification.");
    }

    final accessToken = decoded['access_token'];
    if (response.statusCode != 200 || accessToken is! String || accessToken.isEmpty) {
      throw AuthException(
        decoded['error_description'] as String? ??
            decoded['error'] as String? ??
            "Échec de l'authentification (${response.statusCode}).",
      );
    }

    final expiresIn = decoded['expires_in'];
    return _Tokens(
      accessToken: accessToken,
      refreshToken: decoded['refresh_token'] as String? ?? fallbackRefreshToken,
      expiresAt: expiresIn is int
          ? DateTime.now().add(Duration(seconds: expiresIn))
          : null,
    );
  }

  void _apply(_Tokens tokens) {
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    _expiresAt = tokens.expiresAt;
  }

  Future<void> _persist() async {
    final accessToken = _accessToken;
    if (accessToken == null) return;
    try {
      await _store.write(
        jsonEncode(
          _Tokens(
            accessToken: accessToken,
            refreshToken: _refreshToken,
            expiresAt: _expiresAt,
          ).toJson(),
        ),
      );
    } on Exception {
      // Un stockage indisponible ne doit pas casser une session en cours.
    }
  }

  Future<void> _clear() async {
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    user = null;
    try {
      await _store.delete();
    } on Exception {
      // Rien d'utile à faire si le keystore refuse la suppression.
    }
    try {
      await _sessionStore.delete();
    } on Exception {
      // Une session web orpheline ne doit pas empêcher la déconnexion.
    }
  }

  void _setSignedOut() {
    user = null;
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    status = AuthStatus.signedOut;
  }
}
