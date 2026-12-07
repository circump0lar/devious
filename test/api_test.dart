import 'dart:convert';

import 'package:devious/src/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DeviantArtApi apiAnswering(
  Map<String, Object?> body, {
  int status = 200,
  void Function(http.Request request)? onRequest,
}) {
  return DeviantArtApi(
    client: MockClient((request) async {
      onRequest?.call(request);
      return http.Response(jsonEncode(body), status);
    }),
  );
}

void main() {
  test('construit la bonne URL pour la galerie', () async {
    var seen = '';
    final api = apiAnswering(
      {'has_more': false, 'next_offset': 0, 'results': <Object>[]},
      onRequest: (request) => seen = request.url.toString(),
    );

    await api.gallery('someone', token: 'tok', offset: 48, limit: 24);

    expect(seen, contains('/gallery/all'));
    expect(seen, contains('username=someone'));
    expect(seen, contains('offset=48'));
    expect(seen, contains('limit=24'));
  });

  test('le fil « deviants que je suis » utilise le bon chemin', () async {
    var seen = '';
    final api = apiAnswering(
      {'has_more': false, 'next_offset': 0, 'results': <Object>[]},
      onRequest: (request) => seen = request.url.toString(),
    );

    await api.browseWatched(token: 'tok');

    expect(seen, contains('/browse/deviantsyouwatch'));
  });

  test('fave poste le deviationid et renvoie le total', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true, 'favourites': 42},
      onRequest: (request) => captured = request,
    );

    final total = await api.fave('uuid-1', token: 'tok');

    expect(total, 42);
    expect(captured!.method, 'POST');
    expect(captured!.url.path, endsWith('/collections/fave'));
    expect(captured!.bodyFields['deviationid'], 'uuid-1');
    expect(captured!.headers['Authorization'], 'Bearer tok');
  });

  test('un error_code non nul devient une ApiException', () async {
    final api = apiAnswering(
      {'error': 'invalid_request', 'error_code': 1, 'error_description': 'Déjà en favoris.'},
      status: 400,
    );

    expect(
      () => api.fave('uuid-1', token: 'tok'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Déjà en favoris.')),
    );
  });

  test('downloadSource renvoie l’URL de l’original', () async {
    final api = apiAnswering({
      'src': 'https://cdn/original.png',
      'width': 100,
      'height': 50,
    });

    expect(await api.downloadSource('uuid-1', token: 'tok'), 'https://cdn/original.png');
  });

  test('downloadSource renvoie null sans src', () async {
    final api = apiAnswering({'width': 100, 'height': 50});
    expect(await api.downloadSource('uuid-1', token: 'tok'), isNull);
  });

  test('whoami lit la reponse a la racine (forme reelle)', () async {
    final api = apiAnswering({
      'userid': '42',
      'username': 'noctyris',
      'usericon': 'https://a/x.gif',
      'type': 'regular',
    });

    final user = await api.whoami(token: 'tok');

    expect(user.username, 'noctyris');
    expect(user.userId, '42');
  });

  test('whoami tolere aussi la forme enveloppee {user: …}', () async {
    final api = apiAnswering({
      'user': {'userid': '7', 'username': 'wrapped', 'usericon': ''},
      'counts': {'feedback': 1, 'notes': 2},
    });

    expect((await api.whoami(token: 'tok')).username, 'wrapped');
  });

  test('une 401 donne un message de reconnexion', () async {
    final api = apiAnswering({'error': 'unauthorized'}, status: 401);
    expect(
      () => api.whoami(token: 'tok'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
  });
}
