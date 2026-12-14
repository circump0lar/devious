import 'package:devious/src/links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reconnaît une deviation par son id numérique', () {
    final link = parseDeviantArtLink(
      'https://www.deviantart.com/wlop/art/Nera2-1385671838?token=abc',
    );

    expect(link, isA<DeviationLink>());
    expect((link as DeviationLink).numericId, '1385671838');
    expect(link.uuid, isNull);
  });

  test('reconnaît une deviation par son UUID', () {
    final link = parseDeviantArtLink(
      'https://www.deviantart.com/deviation/'
      'EC3D0A4A-A77A-B733-1B8E-A989C54A4289',
    );

    expect(link, isA<DeviationLink>());
    expect(
      (link as DeviationLink).uuid,
      'EC3D0A4A-A77A-B733-1B8E-A989C54A4289',
    );
  });

  test('reconnaît profils, galeries, favoris et tags', () {
    expect(
      parseDeviantArtLink('https://www.deviantart.com/wlop'),
      isA<ProfileLink>(),
    );
    expect(
      parseDeviantArtLink('https://www.deviantart.com/wlop/gallery/all'),
      isA<GalleryLink>(),
    );
    expect(
      parseDeviantArtLink('https://www.deviantart.com/wlop/favourites'),
      isA<FavoritesLink>(),
    );
    expect(
      parseDeviantArtLink('https://www.deviantart.com/tag/digitalart'),
      isA<TagLink>(),
    );
  });

  test('normalise les liens sans schéma', () {
    expect(
      parseDeviantArtLink('www.deviantart.com/wlop'),
      isA<ProfileLink>(),
    );
    expect(
      parseDeviantArtLink('/wlop/gallery'),
      isA<GalleryLink>(),
    );
  });

  test('laisse les autres sites et les pages inconnues dehors', () {
    expect(parseDeviantArtLink('https://example.com/wlop'), isNull);
    expect(parseDeviantArtLink('https://www.deviantart.com/users/login'), isNull);
    expect(parseDeviantArtLink(null), isNull);
  });
}
