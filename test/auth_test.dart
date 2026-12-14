import 'dart:convert';

import 'package:devious/src/api.dart';
import 'package:devious/src/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryStore implements TokenStore {
  _MemoryStore([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async => value = v;

  @override
  Future<void> delete() async => value = null;
}

class _MemoryWebSessionStore implements WebSessionStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async => value = v;

  @override
  Future<void> delete() async => value = null;
}

class _BrokenStore implements TokenStore {
  @override
  Future<String?> read() async => throw Exception('keystore indisponible');

  @override
  Future<void> write(String value) async => throw Exception('keystore indisponible');

  @override
  Future<void> delete() async => throw Exception('keystore indisponible');
}

DeviantArtApi _apiReturning(String body) => DeviantArtApi(
      client: MockClient((_) async => http.Response(body, 200)),
    );

void main() {
  test('premier lancement : sort de loading, notifie et passe en signedOut', () async {
    final api = _apiReturning('{}');
    final auth = AuthController(api: api, store: _MemoryStore());

    var notifications = 0;
    auth.addListener(() => notifications += 1);

    expect(auth.status, AuthStatus.loading);
    await auth.restore();

    expect(auth.status, AuthStatus.signedOut);
    expect(notifications, greaterThan(0));
  });

  test('stockage en erreur : ne reste pas bloqué en loading', () async {
    final api = _apiReturning('{}');
    final auth = AuthController(
      api: api,
      store: _BrokenStore(),
      webSessionStore: _MemoryWebSessionStore(),
    );

    await auth.restore();

    expect(auth.status, AuthStatus.signedOut);
  });

  test('jeton stocké invalide : signedOut sans exception', () async {
    final api = _apiReturning('{}');
    final auth = AuthController(
      api: api,
      store: _MemoryStore('pas du json'),
      webSessionStore: _MemoryWebSessionStore(),
    );

    await auth.restore();

    expect(auth.status, AuthStatus.signedOut);
  });

  test('session valide restaurée : signedIn et profil chargé', () async {
    final store = _MemoryStore(
      jsonEncode({'access_token': 'tok', 'expires_at': null}),
    );
    final api = DeviantArtApi(
      client: MockClient((_) async => http.Response(
            jsonEncode({
              'user': {'userid': '42', 'username': 'noctyris', 'usericon': ''},
              'counts': {'feedback': 0, 'notes': 0},
            }),
            200,
          )),
    );
    final auth = AuthController(api: api, store: store);

    await auth.restore();

    expect(auth.status, AuthStatus.signedIn);
    expect(auth.user?.username, 'noctyris');
    expect(await auth.accessToken(), 'tok');
  });

  test('jeton non enregistré : accessToken lève une AuthException', () async {
    final auth = AuthController(api: _apiReturning('{}'), store: _MemoryStore());
    await auth.restore();

    expect(auth.accessToken, throwsA(isA<AuthException>()));
  });

  test('la session web est conservée puis effacée à la déconnexion', () async {
    final session = _MemoryWebSessionStore();
    final auth = AuthController(
      api: _apiReturning('{}'),
      store: _MemoryStore(),
      webSessionStore: session,
    );

    await auth.saveWebSession('auth=secret; auth_secure=token');
    expect(await auth.webSessionCookies(), 'auth=secret; auth_secure=token');

    await auth.saveWebSession('   ');
    expect(session.value, 'auth=secret; auth_secure=token');

    await auth.signOut();
    expect(await auth.webSessionCookies(), isNull);
  });
}
