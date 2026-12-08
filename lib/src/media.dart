import 'models.dart';

/// DeviantArt sert les images via un objet `media` : une URI de base, une
/// entrée par taille disponible et des jetons signés qui n'autorisent que le
/// chemin exact pour lequel ils ont été émis.
///
/// Les anciennes deviations portent encore des URLs prêtes dans `content` /
/// `preview` / `thumbs`, et certaines soumissions multi-images n'ont pas de
/// `content` du tout : chaque recherche a donc une chaîne de repli.
String? mediaUrlForType(DeviationMedia? media, DeviationMediaType type) {
  final base = media?.baseUri;
  if (media == null || base == null) return null;

  final buffer = StringBuffer(base);
  final transform = type.transform;
  if (transform != null) {
    buffer.write(transform.replaceAll('<prettyName>', media.prettyName ?? ''));
  }

  if (media.tokens.isNotEmpty) {
    final rawIndex = type.tokenIndex;
    final index = rawIndex != null && rawIndex >= 0 && rawIndex < media.tokens.length
        ? rawIndex
        : 0;
    buffer.write(buffer.toString().contains('?') ? '&' : '?');
    buffer.write('token=');
    buffer.write(media.tokens[index]);
  }

  return buffer.toString();
}

String? buildMediaUrl(
  DeviationMedia? media, [
  List<String> preferredTypes = const ['fullview', 'preview'],
]) {
  if (media == null || media.baseUri == null) return null;

  for (final name in preferredTypes) {
    final match = media.types.where((entry) => entry.type == name);
    if (match.isEmpty) continue;
    return mediaUrlForType(media, match.first);
  }

  return null;
}

String? _thumb(Deviation deviation, {required bool largest}) {
  final usable = deviation.thumbs
      .where((thumb) => thumb.src.isNotEmpty && thumb.width >= 0)
      .toList(growable: false);
  if (usable.isEmpty) return null;
  final best = usable.reduce(
    (a, b) => largest
        ? (b.width > a.width ? b : a)
        : (b.width < a.width ? b : a),
  );
  return best.src;
}

/// Meilleure URL disponible.
///
/// - `full` : vue détail (fullview → content → preview → social).
/// - `small` : vignette la plus légère, pour l'économiseur de données.
/// - défaut : la plus grande vignette, pour la grille.
String? deviationImageUrl(
  Deviation deviation, {
  bool full = false,
  bool small = false,
}) {
  if (full) {
    final fromMedia = buildMediaUrl(deviation.media, const ['fullview', 'original']);
    if (fromMedia != null) return fromMedia;

    final contentSrc = deviation.content?.src;
    if (contentSrc != null && contentSrc.isNotEmpty) return contentSrc;

    final previewFromMedia = buildMediaUrl(deviation.media, const ['preview']);
    if (previewFromMedia != null) return previewFromMedia;

    final previewSrc = deviation.preview?.src;
    if (previewSrc != null && previewSrc.isNotEmpty) return previewSrc;

    final socialSrc = deviation.socialPreview?.src;
    if (socialSrc != null && socialSrc.isNotEmpty) return socialSrc;
  }

  if (small) {
    final thumb = _thumb(deviation, largest: false);
    if (thumb != null) return thumb;
    final previewSrc = deviation.preview?.src;
    if (previewSrc != null && previewSrc.isNotEmpty) return previewSrc;
    final contentSrc = deviation.content?.src;
    if (contentSrc != null && contentSrc.isNotEmpty) return contentSrc;
    return buildMediaUrl(deviation.media, const ['preview', 'fullview']);
  }

  final thumb = _thumb(deviation, largest: true);
  if (thumb != null) return thumb;

  final previewSrc = deviation.preview?.src;
  if (previewSrc != null && previewSrc.isNotEmpty) return previewSrc;

  final contentSrc = deviation.content?.src;
  if (contentSrc != null && contentSrc.isNotEmpty) return contentSrc;

  return buildMediaUrl(deviation.media, const ['preview', 'fullview']);
}

/// Meilleur fichier vidéo disponible, du plus léger au plus lourd selon
/// l'économiseur de données.
String? deviationVideoUrl(Deviation deviation, {bool small = false}) {
  final usable = deviation.videos
      .where((video) => video.src.startsWith('http'))
      .toList(growable: false);
  if (usable.isEmpty) return null;
  usable.sort((a, b) => a.width.compareTo(b.width));
  return (small ? usable.first : usable.last).src;
}

/// Vignette affichée en attendant la lecture d'une vidéo.
String? deviationVideoPoster(Deviation deviation) =>
    deviationImageUrl(deviation, full: false);

/// Ratio largeur / hauteur d'une vignette, 1 par défaut.
double deviationAspectRatio(Deviation deviation) {
  final source = deviation.thumbs.isNotEmpty
      ? deviation.thumbs.first
      : (deviation.preview ?? deviation.content);
  if (source == null || source.width <= 0 || source.height <= 0) return 1;
  return source.width / source.height;
}
