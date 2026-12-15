import 'dart:convert';

import 'package:devious/src/api.dart';
import 'package:devious/src/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DeviantArtApi apiAnswering(
  Object body, {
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

Map<String, Object?> emptyPage() => {
      'has_more': false,
      'next_offset': 0,
      'results': <Object>[],
    };

Map<String, Object?> _sessionMedia({required bool blurred}) {
  final blur = blurred ? ',blur_10' : '';
  return {
    'fileId': 1,
    'width': 800,
    'height': 600,
    'media': {
      'baseUri': 'https://img.example/a.png',
      'prettyName': 'a.png',
      'token': ['tok'],
      'types': [
        {
          't': 'fullview',
          'c': '/v1/fill/w_800,h_600$blur/<prettyName>-full.png',
          'w': 800,
          'h': 600,
          'r': 0,
        },
      ],
    },
  };
}

String _sessionPage({required bool blurred}) {
  final state = {
    '@@entities': {
      'deviationExtended': {
        '1': {
          'additionalMedia': [_sessionMedia(blurred: blurred)],
        },
      },
    },
  };
  final inner = jsonEncode(state);
  return 'window.__INITIAL_STATE__ = JSON.parse(${jsonEncode(inner)})';
}

void main() {
  test('unfave poste sur /collections/unfave avec le dossier', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true},
      onRequest: (request) => captured = request,
    );

    await api.unfave('uuid-1', token: 'tok', folderId: 'folder-9');

    expect(captured!.method, 'POST');
    expect(captured!.url.path, endsWith('/collections/unfave'));
    expect(captured!.bodyFields['deviationid'], 'uuid-1');
    expect(captured!.bodyFields['folderid'], 'folder-9');
  });

  test('fave omet folderid quand aucun dossier n’est choisi', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true, 'favourites': 3},
      onRequest: (request) => captured = request,
    );

    await api.fave('uuid-1', token: 'tok');

    expect(captured!.bodyFields.containsKey('folderid'), isFalse);
  });

  test('copyFaveToFolder range un favori sans dossier dans un dossier', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true},
      onRequest: (request) => captured = request,
    );

    await api.copyFaveToFolder(
      'uuid-1',
      token: 'tok',
      targetFolderId: 'folder-2',
    );

    expect(captured!.method, 'POST');
    expect(
      captured!.url.path,
      endsWith('/collections/folders/copy_deviations'),
    );
    expect(captured!.bodyFields['target_folderid'], 'folder-2');
    expect(captured!.bodyFields['deviationids[]'], 'uuid-1');
  });

  test('deviation demande le contenu mature et lit les vidéos film', () async {
    var seen = '';
    final api = apiAnswering(
      {
        'deviationid': 'u1',
        'title': 'Film',
        'type': 'film',
        'is_mature': true,
        'videos': [
          {'src': 'https://v.example/a.mp4', 'quality': '720p'},
        ],
      },
      onRequest: (request) => seen = request.url.toString(),
    );

    final deviation = await api.deviation('u1', token: 'tok');

    expect(seen, contains('mature_content=true'));
    expect(deviation.isVideo, isTrue);
    expect(deviation.videos.single.src, 'https://v.example/a.mp4');
  });

  test('moveFave poste source, cible et liste des deviations', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true},
      onRequest: (request) => captured = request,
    );

    await api.moveFave(
      'uuid-1',
      token: 'tok',
      sourceFolderId: 'folder-1',
      targetFolderId: 'folder-2',
    );

    expect(captured!.method, 'POST');
    expect(
      captured!.url.path,
      endsWith('/collections/folders/move_deviations'),
    );
    expect(captured!.bodyFields['source_folderid'], 'folder-1');
    expect(captured!.bodyFields['target_folderid'], 'folder-2');
    expect(captured!.bodyFields['deviationids[]'], 'uuid-1');
  });

  test('favouriteFolders lit ext_collection pour le dossier courant', () async {
    var seen = '';
    final api = apiAnswering(
      {
        'metadata': [
          {
            'deviationid': 'uuid-1',
            'collections': [
              {'folderid': 'f1', 'name': 'Inspiration'},
            ],
          },
        ],
      },
      onRequest: (request) => seen = request.url.toString(),
    );

    final folders = await api.favouriteFolders('uuid-1', token: 'tok');

    expect(seen, contains('/deviation/metadata'));
    expect(seen, contains('ext_collection=true'));
    expect(seen, contains('mature_content=true'));
    expect(folders.single.id, 'f1');
    expect(folders.single.name, 'Inspiration');
  });

  test('les listes de dossiers demandent leurs tailles', () async {
    var galleryQuery = '';
    var collectionQuery = '';
    final galleryApi = apiAnswering(
      {'results': <Object>[]},
      onRequest: (request) => galleryQuery = request.url.toString(),
    );
    final collectionApi = apiAnswering(
      {'results': <Object>[]},
      onRequest: (request) => collectionQuery = request.url.toString(),
    );

    await galleryApi.galleryFolders('someone', token: 'tok');
    await collectionApi.collectionFolders(null, token: 'tok');

    expect(galleryQuery, contains('calculate_size=true'));
    expect(galleryQuery, contains('filter_empty_folder=false'));
    expect(collectionQuery, contains('calculate_size=true'));
  });

  test('collectionFolders lit folderid, name et size', () async {
    final api = apiAnswering({
      'results': [
        {'folderid': 'f1', 'name': 'Inspiration', 'size': 12},
        {'folderid': 'f2', 'name': 'Sans compte'},
      ],
    });

    final folders = await api.collectionFolders(null, token: 'tok');

    expect(folders, hasLength(2));
    expect(folders.first.id, 'f1');
    expect(folders.first.name, 'Inspiration');
    expect(folders.first.size, 12);
    expect(folders.last.size, 0);
  });

  test('galleryFolder appelle /gallery/{id} avec username', () async {
    var seen = '';
    final api = apiAnswering(
      emptyPage(),
      onRequest: (request) => seen = request.url.toString(),
    );

    await api.galleryFolder('folder-1', username: 'someone', token: 'tok');

    expect(seen, contains('/gallery/folder-1'));
    expect(seen, contains('username=someone'));
  });

  test('moreLikeThis fusionne les deux groupes sans doublon', () async {
    final api = apiAnswering({
      'seed': {'deviationid': 'seed'},
      'more_from_artist': {
        'deviations': [
          {'deviationid': 'a', 'title': 'A'},
          {'deviationid': 'b', 'title': 'B'},
        ],
      },
      'more_from_da': {
        'deviations': [
          {'deviationid': 'b', 'title': 'B'},
          {'deviationid': 'c', 'title': 'C'},
        ],
      },
    });

    final items = await api.moreLikeThis('seed', token: 'tok');

    expect(items.map((item) => item.id), ['a', 'b', 'c']);
  });

  test('comments lit le fil et ses réponses', () async {
    final api = apiAnswering({
      'thread': [
        {
          'commentid': 'c1',
          'body': 'Superbe',
          'author': {'username': 'fan'},
          'replies': [
            {'commentid': 'c2', 'body': 'Merci', 'author': {'username': 'artist'}},
          ],
        },
      ],
    });

    final comments = await api.comments('uuid', token: 'tok');

    expect(comments, hasLength(1));
    expect(comments.first.body, 'Superbe');
    expect(comments.first.replies.single.author?.username, 'artist');
  });

  test('watch poste les clés imbriquées attendues par l’API', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true},
      onRequest: (request) => captured = request,
    );

    await api.watch('someone', token: 'tok');

    expect(captured!.method, 'POST');
    expect(captured!.url.path, endsWith('/user/friends/watch/someone'));
    expect(captured!.bodyFields['watch[deviations]'], 'true');
  });

  test('unwatch utilise DELETE sur /user/friends/unwatch/{username}', () async {
    http.Request? captured;
    final api = apiAnswering(
      {'success': true},
      onRequest: (request) => captured = request,
    );

    await api.unwatch('someone', token: 'tok');

    expect(captured!.method, 'DELETE');
    expect(captured!.url.path, endsWith('/user/friends/unwatch/someone'));
  });

  test('messages transmet le type demandé', () async {
    var seen = '';
    final api = apiAnswering(
      {'results': [{'messageid': 'm1', 'type': 'comment', 'body': 'salut'}]},
      onRequest: (request) => seen = request.url.toString(),
    );

    final messages = await api.messages('comments', token: 'tok');

    expect(seen, contains('/messages/feedback'));
    expect(seen, contains('type=comments'));
    expect(messages.single.body, 'salut');
  });

  test('profile lit user + stats, y compris is_watching', () async {
    final api = apiAnswering({
      'user': {
        'username': 'someone',
        'usericon': 'https://a/i.gif',
        'tagline': 'artiste',
        'is_watching': true,
      },
      'stats': {'watchers': 42, 'friends': 7},
    });

    final profile = await api.profile('someone', token: 'tok');

    expect(profile.username, 'someone');
    expect(profile.tagline, 'artiste');
    expect(profile.watchers, 42);
    expect(profile.friends, 7);
    expect(profile.isWatching, isTrue);
  });

  test('profile lit aussi la forme à la racine', () async {
    final api = apiAnswering({
      'username': 'root',
      'stats': {'watchers': 1},
    });

    expect((await api.profile('root', token: 'tok')).username, 'root');
  });

  test('friends et searchUsers lisent results', () async {
    final api = apiAnswering({
      'results': [
        {'username': 'a', 'usericon': ''},
        {'username': 'b', 'usericon': ''},
      ],
    });

    expect((await api.friends('me', token: 'tok')).map((u) => u.username), ['a', 'b']);
    expect(
      (await api.searchUsers('a', token: 'tok')).first.username,
      'a',
    );
  });

  test('browse transmet mature_content', () async {
    var seen = '';
    final api = apiAnswering(
      emptyPage(),
      onRequest: (request) => seen = request.url.toString(),
    );

    await api.browse('home', token: 'tok', mature: true);

    expect(seen, contains('mature_content=true'));
  });

  test('galleryFolders appelle /gallery/folders', () async {
    var seen = '';
    final api = apiAnswering(
      {'results': <Object>[]},
      onRequest: (request) => seen = request.url.toString(),
    );

    await api.galleryFolders('someone', token: 'tok');

    expect(seen, contains('/gallery/folders'));
    expect(seen, contains('username=someone'));
  });

  test('pageData lit la pile et la description de la page publique', () async {
    final state = {
      '@@entities': {
        'deviationExtended': {
          '1': {
            'additionalMedia': [
              {
                'fileId': 1,
                'width': 800,
                'height': 600,
                'media': {
                  'baseUri': 'https://img.example/a.png',
                  'prettyName': 'a.png',
                  'token': ['tok'],
                  'types': [
                    {
                      't': 'fullview',
                      'c': '/v1/fill/w_800/<prettyName>-full.png',
                      'w': 800,
                      'h': 600,
                      'r': 0,
                    },
                  ],
                },
              },
            ],
            'descriptionText': {
              'html': {
                'type': 'tiptap',
                'markup': jsonEncode({
                  'document': {
                    'content': [
                      {
                        'type': 'paragraph',
                        'content': [
                          {'type': 'text', 'text': 'Bonjour'},
                        ],
                      },
                    ],
                  },
                }),
              },
            },
          },
        },
      },
    };
    final inner = jsonEncode(state);
    final html = 'window.__INITIAL_STATE__ = JSON.parse(${jsonEncode(inner)})';
    var requests = 0;
    final api = DeviantArtApi(
      client: MockClient((request) async {
        requests++;
        return http.Response.bytes(utf8.encode(html), 200);
      }),
    );
    const deviation = Deviation(
      id: 'd1',
      title: 'T',
      url: 'https://www.deviantart.com/x/art/y-1',
    );

    final data = await api.pageData(deviation);
    final second = await api.pageData(deviation);

    expect(requests, 1);
    expect(data.stack, hasLength(1));
    expect(data.description.isEmpty, isFalse);
    expect(identical(data, second), isTrue);
  });

  test('pageData recharge la page avec les cookies pour une vidéo masquée', () async {
    String videoPage({required bool unlocked}) {
      final state = {
        '@@entities': {
          'deviationExtended': {'1': <String, Object?>{}},
          'deviation': {
            '1': {
              'deviationId': 1,
              'type': 'film',
              'isVideo': true,
              'media': {
                'baseUri': 'https://img.example/poster.jpg',
                'prettyName': 'poster',
                'token': ['tok'],
                'types': [
                  if (unlocked)
                    {
                      't': 'video',
                      'b': 'https://video.example/b.mp4',
                      'q': '720p',
                      'w': 1280,
                      'h': 720,
                    }
                  else
                    {
                      't': 'preview',
                      'c': '/v1/preview.jpg?blur_10',
                      'w': 640,
                      'h': 360,
                    },
                ],
              },
            },
          },
        },
      };
      final inner = jsonEncode(state);
      return 'window.__INITIAL_STATE__ = JSON.parse(${jsonEncode(inner)})';
    }

    final cookieHeaders = <String?>[];
    final api = DeviantArtApi(
      webSession: () async => 'auth=secret',
      client: MockClient((request) async {
        final cookie = request.headers['cookie'];
        cookieHeaders.add(cookie);
        return http.Response.bytes(
          utf8.encode(videoPage(unlocked: cookie != null)),
          200,
        );
      }),
    );
    const deviation = Deviation(
      id: '1',
      title: 'Film',
      type: 'film',
      url: 'https://www.deviantart.com/x/art/Film-1',
      isMature: true,
    );

    final data = await api.pageData(deviation);

    expect(cookieHeaders, [null, 'auth=secret']);
    expect(data.mainLocked, isFalse);
    expect(data.videos.single.src, 'https://video.example/b.mp4');
  });

  test('pageData débloque les fichiers avec les cookies de session web', () async {
    final cookieHeaders = <String?>[];
    final api = DeviantArtApi(
      webSession: () async => 'auth=secret; auth_secure=token',
      client: MockClient((request) async {
        final cookie = request.headers['cookie'];
        cookieHeaders.add(cookie);
        return http.Response.bytes(
          utf8.encode(_sessionPage(blurred: cookie == null)),
          200,
        );
      }),
    );
    const deviation = Deviation(
      id: 'd1',
      title: 'T',
      url: 'https://www.deviantart.com/x/art/y-1',
    );

    final data = await api.pageData(deviation);

    expect(cookieHeaders, [null, 'auth=secret; auth_secure=token']);
    expect(data.lockedCount, 0);
    expect(data.stack, hasLength(1));
    expect(data.stack.single.content?.src, isNot(contains('blur_')));
  });
}
