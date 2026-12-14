import 'dart:convert';

import 'package:devious/src/description.dart';
import 'package:devious/src/media.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _media() => {
  'baseUri': 'https://img.example/a.png',
  'prettyName': 'a.png',
  'token': ['tok'],
  'types': [
    {
      't': 'fullview',
      'c': '/v1/fill/w_900,h_1200/<prettyName>-full.png',
      'w': 900,
      'h': 1200,
      'r': 0,
    },
    {
      't': 'preview',
      'c': '/v1/fill/w_300,h_400/<prettyName>-pre.png',
      'w': 300,
      'h': 400,
      'r': 0,
    },
  ],
};

String _markup() => jsonEncode({
  'version': '1',
  'document': {
    'type': 'doc',
    'content': [
      {
        'type': 'paragraph',
        'content': [
          {'type': 'text', 'text': 'Bonjour '},
          {
            'type': 'text',
            'text': 'le site',
            'marks': [
              {
                'type': 'link',
                'attrs': {'href': 'https://example.com'},
              },
            ],
          },
          {'type': 'hardBreak'},
          {'type': 'text', 'text': 'deuxième ligne'},
        ],
      },
      {
        'type': 'da-deviation',
        'attrs': {
          'deviation': {
            'deviationId': 123,
            'title': 'Image intégrée',
            'url': 'https://www.deviantart.com/x/art/y-123',
            'isMature': true,
            'author': {
              'userId': 42,
              'username': 'noctyris',
              'usericon': 'https://a/x.png',
            },
            'media': _media(),
          },
        },
      },
      {
        'type': 'bulletList',
        'content': [
          {
            'type': 'listItem',
            'content': [
              {
                'type': 'paragraph',
                'content': [
                  {'type': 'text', 'text': 'une puce'},
                ],
              },
            ],
          },
        ],
      },
    ],
  },
});

void main() {
  test('extrait le texte, les liens et les sauts de ligne', () {
    final description = parseDescriptionMarkup(_markup());

    expect(description.blocks, hasLength(3));
    final paragraph = description.blocks.first as DescriptionParagraph;
    expect(
      paragraph.runs.map((run) => run.text).join(),
      'Bonjour le site\ndeuxième ligne',
    );
    expect(
      paragraph.runs.firstWhere((run) => run.href != null).href,
      'https://example.com',
    );
  });

  test('convertit un bloc da-deviation en image avec son média', () {
    final description = parseDescriptionMarkup(_markup());
    final image = description.blocks.whereType<DescriptionImage>().single;
    final deviation = image.deviation!;

    expect(deviation.id, '123');
    expect(deviation.title, 'Image intégrée');
    expect(deviation.author?.username, 'noctyris');
    expect(deviation.isMature, isTrue);
    expect(deviation.content?.width, 900);
    expect(deviation.content?.height, 1200);
    final url = deviationImageUrl(deviation, full: true);
    expect(url, contains('https://img.example/a.png'));
    expect(url, contains('token=tok'));
  });

  test('garde les listes sous forme de puces', () {
    final description = parseDescriptionMarkup(_markup());
    final bullet = description.blocks.last as DescriptionParagraph;

    expect(bullet.runs.first.text, '• ');
    expect(bullet.runs.map((run) => run.text).join(), '• une puce');
  });

  test('description vide ou invalide', () {
    expect(parseDescriptionMarkup(null).isEmpty, isTrue);
    expect(parseDescriptionMarkup('').isEmpty, isTrue);
    expect(parseDescriptionMarkup('{').isEmpty, isTrue);
    expect(descriptionFromText(null).isEmpty, isTrue);
    expect(descriptionFromText('  ').isEmpty, isTrue);
    expect(descriptionFromText('texte').blocks, hasLength(1));
  });
}
