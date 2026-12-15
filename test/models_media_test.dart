import 'package:devious/src/media.dart';
import 'package:devious/src/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('une deviation vidéo expose ses fichiers et le meilleur débit', () {
    final deviation = Deviation.tryParse({
      'deviationid': 'v1',
      'title': 'Clip',
      'type': 'video',
      'videos': [
        {'src': 'https://cdn/lo.mp4', 'quality': '480p', 'width': 640},
        {'src': 'https://cdn/hi.mp4', 'quality': '1080p', 'width': 1920},
      ],
    })!;

    expect(deviation.isVideo, isTrue);
    expect(deviation.videos, hasLength(2));
    expect(deviationVideoUrl(deviation), 'https://cdn/hi.mp4');
    expect(deviationVideoUrl(deviation, small: true), 'https://cdn/lo.mp4');
  });

  test('une vidéo film lit aussi les formats vidéo de l’objet media', () {
    final deviation = Deviation.tryParse({
      'deviationid': 'f1',
      'title': 'Film',
      'type': 'film',
      'is_mature': true,
      'media': {
        'baseUri': 'https://img.example/poster.jpg',
        'prettyName': 'poster',
        'token': ['tok'],
        'types': [
          {'t': 'preview', 'c': '/preview.jpg', 'w': 640, 'h': 360, 'r': 0},
          {
            't': 'video',
            'b': 'https://video.example/720.mp4',
            'q': '720p',
            'd': 120,
            'w': 1280,
            'h': 720,
            'f': 1000,
          },
        ],
      },
    })!;

    expect(deviation.isVideo, isTrue);
    expect(deviation.videos.single.src, 'https://video.example/720.mp4');
    expect(deviation.videos.single.quality, '720p');
    expect(deviationVideoUrl(deviation), 'https://video.example/720.mp4');
  });

  test('classe les qualités et passe les vieilles URLs http en https', () {
    final deviation = Deviation.tryParse({
      'deviationid': 'v2',
      'title': 'Clip',
      'type': 'film',
      'videos': [
        {'src': 'http://cdn/low.mp4', 'quality': '480p', 'filesize': 10},
        {'src': 'https://cdn/high.mp4', 'quality': '1080p', 'filesize': 30},
        {'src': 'https://cdn/mid.mp4', 'quality': '720p', 'filesize': 20},
      ],
    })!;

    expect(deviationVideoUrls(deviation), [
      'https://cdn/high.mp4',
      'https://cdn/mid.mp4',
      'https://cdn/low.mp4',
    ]);
    expect(
      deviationVideoUrls(deviation, small: true).first,
      'https://cdn/low.mp4',
    );
  });

  test('une deviation image n’est pas marquée vidéo', () {
    final deviation = Deviation.tryParse({
      'deviationid': 'i1',
      'title': 'Art',
      'type': 'image',
      'content': {'src': 'https://cdn/a.png', 'width': 800, 'height': 600},
    })!;

    expect(deviation.isVideo, isFalse);
    expect(deviationVideoUrl(deviation), isNull);
  });

  test('stack est lu sous forme de liste, avec ses sous-deviations', () {
    final deviation = Deviation.tryParse({
      'deviationid': 's1',
      'title': 'Pile',
      'stack': [
        {
          'deviationid': 's1',
          'title': 'Pile 1',
          'content': {'src': 'https://cdn/1.png', 'width': 900, 'height': 900},
        },
        {
          'deviationid': 's2',
          'title': 'Pile 2',
          'videos': [
            {'src': 'https://cdn/2.mp4', 'width': 1280},
          ],
        },
      ],
    })!;

    expect(deviation.isStack, isTrue);
    expect(deviation.stack.map((item) => item.id), ['s1', 's2']);
    expect(deviation.stack.last.isVideo, isTrue);
  });

  test('une pile peut aussi arriver sous la forme {deviations: [...]}', () {
    final deviation = Deviation.tryParse({
      'deviationid': 's1',
      'stackid': 'stack-9',
      'stack': {
        'deviations': [
          {'deviationid': 's1', 'title': 'A'},
          {'deviationid': 's2', 'title': 'B'},
          {'deviationid': 's3', 'title': 'C'},
        ],
      },
    })!;

    expect(deviation.stackId, 'stack-9');
    expect(deviation.stack, hasLength(3));
    expect(deviation.isStack, isTrue);
  });

  test('une deviation simple n’est pas une pile', () {
    final deviation = Deviation.tryParse({
      'deviationid': 'd1',
      'title': 'Seule',
    })!;

    expect(deviation.isStack, isFalse);
    expect(deviation.stack, isEmpty);
  });

  test('lit is_favourited pour initialiser le cœur du détail', () {
    final favourited = Deviation.tryParse({
      'deviationid': 'd1',
      'title': 'Favori',
      'is_favourited': true,
    })!;
    final plain = Deviation.tryParse({
      'deviationid': 'd2',
      'title': 'Pas favori',
    })!;

    expect(favourited.isFavourited, isTrue);
    expect(plain.isFavourited, isFalse);
  });
}
