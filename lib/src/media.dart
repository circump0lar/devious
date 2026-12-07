import 'models.dart';

/// DeviantArt sert les images via un objet `media` : une URI de base, une
/// entrée par taille disponible et des jetons signés qui n'autorisent que le
/// chemin exact pour lequel ils ont été émis.
///
/// Les anciennes deviations portent encore des URLs prêtes dans `content` /
/// `preview` / `thumbs`, et certaines soumissions multi-images n'ont pas de
/// `content` du tout : chaque recherche a donc une chaîne de repli.
String? buildMediaUrl(
  DeviationMedia? media, [
  List<String> preferredTypes = const ['fullview', 'preview'],
]) {
  final base = media?.baseUri;
  if (media == null || base == null) return null;

  for (final name in preferredTypes) {
    final match = media.types.where((entry) => entry.type == name);
    if (match.isEmpty) continue;

    final type = match.first;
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

  return null;
}

String? _largestThumb(Deviation deviation) {
  if (deviation.thumbs.isEmpty) return null;
  final best = deviation.thumbs.reduce(
    (widest, thumb) => thumb.width > widest.width ? thumb : widest,
  );
  return best.src.isEmpty ? null : best.src;
}

/// Meilleure URL disponible : `full` pour la vue détail, `thumb` pour la grille.
String? deviationImageUrl(Deviation deviation, {bool full = false}) {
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

  final thumb = _largestThumb(deviation);
  if (thumb != null) return thumb;

  final previewSrc = deviation.preview?.src;
  if (previewSrc != null && previewSrc.isNotEmpty) return previewSrc;

  final contentSrc = deviation.content?.src;
  if (contentSrc != null && contentSrc.isNotEmpty) return contentSrc;

  return buildMediaUrl(deviation.media, const ['preview', 'fullview']);
}

/// Ratio largeur / hauteur d'une vignette, 1 par défaut.
double deviationAspectRatio(Deviation deviation) {
  final source = deviation.thumbs.isNotEmpty
      ? deviation.thumbs.first
      : (deviation.preview ?? deviation.content);
  if (source == null || source.width <= 0 || source.height <= 0) return 1;
  return source.width / source.height;
}
