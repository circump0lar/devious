import 'dart:convert';

import 'package:devious/src/description.dart';
import 'package:devious/src/models.dart';
import 'package:devious/src/stack.dart';
import 'package:flutter_test/flutter_test.dart';

const _parent = Deviation(
  id: 'DEV-1',
  title: 'Pile',
  url: 'https://www.deviantart.com/someone/art/Pile-1',
);

/// La page embarque `additionalMedia` comme une chaîne JSON dans une chaîne
/// JSON : chaque guillemet est précédé d'un antislash.
const _html = r'''
<script>window.__DATA__ = "{\"deviation\":{\"additionalMedia\":[{\"fileId\":11,\"type\":\"png\",\"width\":900,\"height\":1200,\"media\":{\"baseUri\":\"https://img.example/a.png\",\"prettyName\":\"a.png\",\"token\":[\"tok-a\"],\"types\":[{\"t\":\"fullview\",\"c\":\"/v1/fill/w_900,h_1200/<prettyName>-full.jpg\",\"w\":900,\"h\":1200,\"r\":0},{\"t\":\"preview\",\"c\":\"/v1/fill/w_730,h_973/<prettyName>-pre.jpg\",\"w\":730,\"h\":973,\"r\":0}]}},{\"fileId\":12,\"type\":\"mp4\",\"width\":1280,\"height\":720,\"media\":{\"baseUri\":\"https://img.example/b.png\",\"prettyName\":\"b.png\",\"token\":[\"tok-b\"],\"types\":[{\"t\":\"preview\",\"c\":\"/v1/fill/w_730/<prettyName>-pre.jpg\",\"w\":730,\"h\":410,\"r\":0},{\"t\":\"video\",\"b\":\"https://video.example/b-720.mp4\",\"q\":\"720p\",\"d\":42,\"w\":1280,\"h\":720}]}}],\"next\":true}}</script>
''';

Map<String, Object?> _additional({bool blurred = false}) {
  final blur = blurred ? ',blur_10' : '';
  return {
    'fileId': 11,
    'type': 'png',
    'width': 900,
    'height': 1200,
    'position': 1,
    'media': {
      'baseUri': 'https://img.example/a.png',
      'prettyName': 'a.png',
      'token': ['tok-a'],
      'types': [
        {
          't': 'fullview',
          'c': '/v1/fill/w_900,h_1200$blur/<prettyName>-full.png',
          'w': 900,
          'h': 1200,
          'r': 0,
        },
        {
          't': 'preview',
          'c': '/v1/fill/w_300,h_400$blur/<prettyName>-pre.png',
          'w': 300,
          'h': 400,
          'r': 0,
        },
      ],
    },
  };
}

Map<String, Object?> _descriptionDoc() => {
  'version': '1',
  'document': {
    'type': 'doc',
    'content': [
      {
        'type': 'paragraph',
        'content': [
          {'type': 'text', 'text': 'Une description'},
        ],
      },
      {
        'type': 'da-deviation',
        'attrs': {
          'deviation': {
            'deviationId': 77,
            'title': 'Image dans la description',
            'media': _additional()['media'],
          },
        },
      },
    ],
  },
};

String _stateHtml({
  required List<Map<String, Object?>> additionalMedia,
  Map<String, Object?>? description,
  String? deviationUuid,
  Map<String, Object?>? mainDeviation,
}) {
  final state = {
    '@@entities': {
      'deviationExtended': {
        '42': {
          'deviationUuid': ?deviationUuid,
          'additionalMedia': additionalMedia,
          if (description != null)
            'descriptionText': {
              'excerpt': 'Une description',
              'html': {'type': 'tiptap', 'markup': jsonEncode(description)},
            },
        },
      },
      if (mainDeviation != null) 'deviation': {'42': mainDeviation},
    },
  };
  final inner = jsonEncode(state);
  return 'window.__INITIAL_STATE__ = JSON.parse(${jsonEncode(inner)})';
}

void main() {
  test('extrait les fichiers supplémentaires et reconstruit les URLs', () {
    final stack = parseAdditionalMedia(_html, _parent);

    expect(stack, hasLength(2));
    expect(stack.first.id, isNot(_parent.id));
    expect(
      stack.first.content?.src,
      contains('/v1/fill/w_900,h_1200/a.png-full.jpg'),
    );
    expect(stack.first.content?.src, contains('token=tok-a'));
    expect(stack.first.thumbs.single.src, isNotEmpty);
  });

  test('reconnaît une vidéo supplémentaire via son URL directe', () {
    final stack = parseAdditionalMedia(_html, _parent);
    final video = stack.last;

    expect(video.isVideo, isTrue);
    expect(video.videos.single.src, 'https://video.example/b-720.mp4');
    expect(video.videos.single.quality, '720p');
    expect(video.videos.single.duration, 42);
    expect(video.videos.single.width, 1280);
  });

  test('ignore une variante volontairement floutée', () {
    const blurred = r'''
{"additionalMedia":[{"fileId":1,"type":"png","width":900,"height":900,"media":{"baseUri":"https://img.example/a.png","prettyName":"a.png","token":["tok"],"types":[{"t":"fullview","c":"/v1/fill/w_900,h_900,blur_103/<prettyName>-full.jpg","r":0},{"t":"preview","c":"/v1/fill/w_730,h_730,blur_47/<prettyName>-pre.jpg","r":0}]}}]}
''';

    expect(parseAdditionalMedia(blurred, _parent), isEmpty);
  });

  test('utilise le jeton file.download quand fullview est brut', () {
    const raw = r'''
{"additionalMedia":[{"fileId":2,"type":"png","width":900,"height":900,"media":{"baseUri":"https://img.example/a.png","prettyName":"a.png","token":["tok-ops","tok-download"],"types":[{"t":"preview","c":"/v1/fill/w_128,h_128/<prettyName>-pre.jpg","r":0},{"t":"fullview","r":1}]}}]}
''';

    final stack = parseAdditionalMedia(raw, _parent);

    expect(stack, hasLength(1));
    expect(
      stack.single.content?.src,
      'https://img.example/a.png?token=tok-download',
    );
  });

  test('renvoie une liste vide sans additionalMedia', () {
    expect(parseAdditionalMedia('<html>rien</html>', _parent), isEmpty);
  });

  test('ignore un JSON tronqué sans lever d’exception', () {
    expect(
      parseAdditionalMedia(r'{\"additionalMedia\":[{\"fileId\":1', _parent),
      isEmpty,
    );
  });

  test('lit l’état initial : fichiers supplémentaires et description', () {
    final data = parseDeviationPage(
      _stateHtml(
        additionalMedia: [_additional()],
        description: _descriptionDoc(),
      ),
      _parent,
    );

    expect(data.additionalCount, 1);
    expect(data.lockedCount, 0);
    expect(data.stack, hasLength(1));
    expect(data.stack.single.content?.src, contains('token=tok-a'));
    expect(data.description.blocks, hasLength(2));
    expect(data.description.blocks.whereType<DescriptionImage>(), hasLength(1));
  });

  test('compte un fichier flouté sans l’ajouter à la pile', () {
    final data = parseDeviationPage(
      _stateHtml(additionalMedia: [_additional(blurred: true)]),
      _parent,
    );

    expect(data.stack, isEmpty);
    expect(data.lockedCount, 1);
    expect(data.additionalCount, 1);
  });

  test('sans descriptionText, la description reste vide', () {
    final data = parseDeviationPage(
      _stateHtml(additionalMedia: const []),
      _parent,
    );

    expect(data.description.isEmpty, isTrue);
  });

  test('lit l’UUID porté par la page publique', () {
    const uuid = 'EC3D0A4A-A77A-B733-1B8E-A989C54A4289';
    final html = _stateHtml(
      additionalMedia: const [],
      deviationUuid: uuid,
    );

    expect(parseDeviationUuid(html), uuid);
  });

  test('lit les vidéos du fichier principal dans l’état de la page', () {
    final data = parseDeviationPage(
      _stateHtml(
        additionalMedia: const [],
        mainDeviation: {
          'deviationId': 42,
          'type': 'film',
          'isVideo': true,
          'media': {
            'baseUri': 'https://img.example/poster.jpg',
            'prettyName': 'poster',
            'token': ['tok'],
            'types': [
              {
                't': 'video',
                'b': 'https://video.example/1080.mp4',
                'q': '1080p',
                'w': 1920,
                'h': 1080,
              },
            ],
          },
        },
      ),
      _parent,
    );

    expect(data.videos.single.src, 'https://video.example/1080.mp4');
    expect(data.mainLocked, isFalse);
  });

  test('signale une vidéo principale verrouillée sans URL de lecture', () {
    final data = parseDeviationPage(
      _stateHtml(
        additionalMedia: const [],
        mainDeviation: {
          'deviationId': 42,
          'type': 'film',
          'isVideo': true,
          'media': {
            'baseUri': 'https://img.example/poster.jpg',
            'prettyName': 'poster',
            'types': [
              {
                't': 'preview',
                'c': '/preview.jpg?blur_10',
                'w': 640,
                'h': 360,
              },
            ],
          },
        },
      ),
      _parent,
    );

    expect(data.videos, isEmpty);
    expect(data.mainLocked, isTrue);
  });
}
