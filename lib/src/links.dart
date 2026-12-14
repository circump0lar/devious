/// Cible native d'un lien DeviantArt.
sealed class DeviantArtLink {
  const DeviantArtLink(this.url);

  final String url;
}

/// Lien vers une deviation. `uuid` est connu quand l'URL le contient ;
/// sinon `numericId` doit être résolu via la page publique.
final class DeviationLink extends DeviantArtLink {
  const DeviationLink(super.url, {this.uuid, this.numericId});

  final String? uuid;
  final String? numericId;
}

final class ProfileLink extends DeviantArtLink {
  const ProfileLink(super.url, this.username);

  final String username;
}

final class GalleryLink extends DeviantArtLink {
  const GalleryLink(super.url, this.username);

  final String username;
}

final class FavoritesLink extends DeviantArtLink {
  const FavoritesLink(super.url, this.username);

  final String username;
}

final class TagLink extends DeviantArtLink {
  const TagLink(super.url, this.tag);

  final String tag;
}

final _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final _usernamePattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$');

/// Chemins de premier niveau qui ne sont pas des noms de deviants.
const _reserved = {
  'about',
  'apps',
  'art',
  'core',
  'daily-deviations',
  'developers',
  'download',
  'help',
  'join',
  'policy',
  'prints',
  'search',
  'settings',
  'shop',
  'studio',
  'submit',
  'tag',
  'topic',
  'users',
  'watch',
};

/// Vrai pour une URL (ou un chemin) qui pointe vers DeviantArt.
bool isDeviantArtUrl(String? raw) => deviantArtUri(raw) != null;

/// Analyse un lien DeviantArt sans effectuer de réseau.
///
/// Les liens non reconnus (journal, recherche, pages système…) renvoient
/// `null` : ils seront ouverts dans une WebView interne par l'écran appelant.
DeviantArtLink? parseDeviantArtLink(String? raw) {
  final uri = deviantArtUri(raw);
  if (uri == null) return null;
  final value = uri.toString();

  final segments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (segments.isEmpty) return null;

  final first = segments.first.toLowerCase();

  if (first == 'deviation' &&
      segments.length >= 2 &&
      _uuidPattern.hasMatch(segments[1])) {
    return DeviationLink(value, uuid: segments[1]);
  }

  if (first == 'tag' && segments.length >= 2) {
    return TagLink(value, segments[1]);
  }

  if (first == 'art' && segments.length >= 2) {
    final numeric = _numericId(segments[1]);
    if (numeric != null) return DeviationLink(value, numericId: numeric);
  }

  if (segments.length >= 3 && segments[1].toLowerCase() == 'art') {
    final numeric = _numericId(segments[2]);
    if (numeric != null) return DeviationLink(value, numericId: numeric);
  }

  final username = segments.first;
  final section = segments.length >= 2 ? segments[1].toLowerCase() : null;
  if (_validUsername(username)) {
    if (section == 'gallery') return GalleryLink(value, username);
    if (section == 'favourites' || section == 'favorites') {
      return FavoritesLink(value, username);
    }
    if (segments.length == 1 && !_reserved.contains(first)) {
      return ProfileLink(value, username);
    }
  }

  return null;
}

/// Normalise un lien DeviantArt (schéma, chemin relatif) et renvoie son URI.
Uri? deviantArtUri(String? raw) {
  var value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  if (value.startsWith('//')) {
    value = 'https:$value';
  } else if (value.startsWith('/')) {
    value = 'https://www.deviantart.com$value';
  } else if (value.startsWith('www.deviantart.com/') ||
      value.startsWith('deviantart.com/')) {
    value = 'https://$value';
  }

  final uri = Uri.tryParse(value);
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;

  final host = uri.host.toLowerCase();
  if (host != 'deviantart.com' && !host.endsWith('.deviantart.com')) {
    return null;
  }
  return uri;
}

String? _numericId(String slug) {
  final match = RegExp(r'(?:^|-)(\d+)$').firstMatch(slug);
  return match?.group(1);
}

bool _validUsername(String value) =>
    !_reserved.contains(value.toLowerCase()) &&
    _usernamePattern.hasMatch(value);
