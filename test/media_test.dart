import 'package:devious/src/media.dart';
import 'package:devious/src/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> deviationJson({Map<String, Object?>? media}) => {
      'deviationid': 'abc-123',
      'title': 'Test',
      'thumbs': [
        {'src': 'https://cdn/small.jpg', 'width': 100, 'height': 100},
        {'src': 'https://cdn/large.jpg', 'width': 400, 'height': 300},
      ],
      'media': ?media,
    };

void main() {
  test('préfère le plus grand thumb pour la grille', () {
    final deviation = Deviation.tryParse(deviationJson())!;
    expect(deviationImageUrl(deviation), 'https://cdn/large.jpg');
  });

  test('utilise content pour la vue détaillée', () {
    final deviation = Deviation.tryParse({
      ...deviationJson(),
      'content': {'src': 'https://cdn/full.jpg', 'width': 1600, 'height': 1200},
    })!;
    expect(deviationImageUrl(deviation, full: true), 'https://cdn/full.jpg');
  });

  test('construit l’URL media (baseUri + suffixe + token indexé)', () {
    final deviation = Deviation.tryParse(deviationJson(media: {
      'baseUri': 'https://images-wixmp.example/customAPI/f/cc0/',
      'prettyName': 'art-by-someone',
      'token': ['tok-0', 'tok-1'],
      'types': [
        {'t': 'preview', 'c': '/v1/fill/art-by-someone.jpg', 'w': 414, 'h': 414, 'r': 0},
        {'t': 'fullview', 'c': '/v1/fit/art-by-someone.jpg', 'w': 1920, 'h': 1080, 'r': 1},
      ],
    }))!;

    expect(
      deviationImageUrl(deviation, full: true),
      'https://images-wixmp.example/customAPI/f/cc0//v1/fit/art-by-someone.jpg?token=tok-1',
    );
  });

  test('retombe sur preview quand fullview est absent', () {
    final deviation = Deviation.tryParse(deviationJson(media: {
      'baseUri': 'https://images-wixmp.example/base',
      'token': ['tok'],
      'types': [
        {'t': 'preview', 'c': '/preview.jpg', 'w': 10, 'h': 10},
      ],
    }))!;

    expect(
      deviationImageUrl(deviation, full: true),
      'https://images-wixmp.example/base/preview.jpg?token=tok',
    );
  });

  test('accepte un token unique et un index hors bornes', () {
    final deviation = Deviation.tryParse(deviationJson(media: {
      'baseUri': 'https://img/base',
      'token': 'solo',
      'types': [
        {'t': 'fullview', 'c': '/f.jpg', 'w': 1, 'h': 1, 'r': 9},
      ],
    }))!;

    expect(deviationImageUrl(deviation, full: true), 'https://img/base/f.jpg?token=solo');
  });

  test('renvoie null sans aucune image', () {
    final deviation = Deviation.tryParse({'deviationid': 'x', 'title': 'vide'})!;
    expect(deviationImageUrl(deviation, full: true), isNull);
  });

  test('calcule le ratio depuis la première vignette', () {
    final deviation = Deviation.tryParse(deviationJson())!;
    expect(deviationAspectRatio(deviation), 1);
  });

  test('ignore une deviation sans identifiant', () {
    expect(Deviation.tryParse({'title': 'sans id'}), isNull);
  });
}
