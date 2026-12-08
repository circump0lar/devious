import 'dart:convert';

import 'media.dart';
import 'models.dart';

/// Extrait les fichiers supplémentaires d'une publication multi-images.
///
/// L'API OAuth ne renvoie que le premier fichier : les autres n'existent que
/// dans le JSON `additionalMedia` embarqué dans la page publique de la
/// deviation. On le lit donc directement, sans session ni cookie. Le JSON est
/// échappé deux fois (chaîne dans la page), d'où le déséchappement.
List<Deviation> parseAdditionalMedia(String html, Deviation parent) {
  var marker = html.indexOf(r'\"additionalMedia\":');
  if (marker < 0) marker = html.indexOf('additionalMedia');
  if (marker < 0) return const [];

  final start = html.indexOf('[', marker);
  if (start < 0) return const [];

  final end = _arrayEnd(html, start);
  if (end < 0) return const [];

  final decoded = html
      .substring(start, end)
      .replaceAll(r'\"', '"')
      .replaceAll(r"\'", "'")
      .replaceAll(r'\\', r'\');

  Object? parsed;
  try {
    parsed = jsonDecode(decoded);
  } on FormatException {
    return const [];
  }
  if (parsed is! List) return const [];

  final result = <Deviation>[];
  for (var index = 0; index < parsed.length; index++) {
    final item = _fromAdditional(parsed[index], parent, index);
    if (item != null) result.add(item);
  }
  return result;
}

/// Fin de l'array en ignorant les crochets situés dans les chaînes échappées.
int _arrayEnd(String source, int start) {
  var depth = 0;
  var inString = false;
  var escaped = false;

  for (var index = start; index < source.length; index++) {
    final char = source[index];

    if (escaped) {
      escaped = false;
      continue;
    }
    if (char == r'\') {
      escaped = true;
      continue;
    }
    if (char == '"') {
      inString = !inString;
      continue;
    }
    if (inString) continue;

    if (char == '[') depth++;
    if (char == ']') {
      depth--;
      if (depth == 0) return index + 1;
    }
  }
  return -1;
}

Deviation? _fromAdditional(Object? raw, Deviation parent, int index) {
  if (raw is! Map) return null;

  final media = DeviationMedia.tryParse(raw['media']);
  if (media == null) return null;

  final width = raw['width'] is int ? raw['width'] as int : 0;
  final height = raw['height'] is int ? raw['height'] as int : 0;

  final videoFormats = media.types
      .where((type) => type.baseUrl != null && type.type == 'video')
      .toList(growable: false)
    ..sort((a, b) => (a.width ?? 0).compareTo(b.width ?? 0));

  final videos = videoFormats.isEmpty
      ? const <DeviationVideo>[]
      : <DeviationVideo>[
          DeviationVideo(
            src: videoFormats.last.baseUrl!,
            quality: videoFormats.last.quality,
            width: videoFormats.last.width ?? width,
            height: videoFormats.last.height ?? height,
            duration: videoFormats.last.duration ?? 0,
          ),
        ];

  // Une partie des publications n'expose que des aperçus floutés aux clients
  // anonymes (transformation `blur_N`). Mieux vaut ne pas montrer de pile du
  // tout que d'afficher des images volontairement illisibles.
  final full = _sharpUrl(media, const ['original', 'fullview', 'preview']);
  final preview = _sharpUrl(media, const ['preview', 'fullview', 'original']);
  final thumb = _sharpUrl(
    media,
    const ['300W', '375W', '400T', 'preview', 'fullview'],
  );

  if (full == null && preview == null && videos.isEmpty) return null;

  return Deviation(
    id: '${parent.id}-${index + 1}',
    title: parent.title,
    type: videos.isNotEmpty ? 'video' : 'image',
    url: parent.url,
    categoryPath: parent.categoryPath,
    author: parent.author,
    publishedTime: parent.publishedTime,
    isMature: parent.isMature,
    excerpt: parent.excerpt,
    thumbs: thumb == null
        ? const []
        : [DeviationImage(src: thumb, width: width, height: height)],
    preview: preview == null
        ? null
        : DeviationImage(src: preview, width: width, height: height),
    content: full == null
        ? null
        : DeviationImage(src: full, width: width, height: height),
    media: media,
    videos: videos,
  );
}

/// Première variante non floutée parmi `names`.
String? _sharpUrl(DeviationMedia media, List<String> names) {
  for (final name in names) {
    for (final type in media.types) {
      if (type.type != name) continue;
      if (_isBlurred(type.transform)) continue;
      final url = mediaUrlForType(media, type);
      if (url != null) return url;
    }
  }
  return null;
}

bool _isBlurred(String? transform) {
  if (transform == null) return false;
  final match = RegExp(r'blur_(\d+)').firstMatch(transform);
  if (match == null) return false;
  return (int.tryParse(match.group(1) ?? '') ?? 0) > 0;
}
