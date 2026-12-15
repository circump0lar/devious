import 'dart:convert';

import 'description.dart';
import 'media.dart';
import 'models.dart';

/// Données extraites de la page publique d'une deviation : fichiers
/// supplémentaires et description de l'artiste.
class DeviationPageData {
  const DeviationPageData({
    this.stack = const <Deviation>[],
    this.description = Description.empty,
    this.additionalCount = 0,
    this.lockedCount = 0,
    this.videos = const <DeviationVideo>[],
    this.mainLocked = false,
  });

  final List<Deviation> stack;
  final Description description;

  /// Nombre d'entrées présentes dans `additionalMedia`, y compris celles que
  /// le serveur ne sert qu'en version floutée aux visiteurs anonymes.
  final int additionalCount;

  /// Entrées floutées faute de session web (deviations matures).
  final int lockedCount;

  /// Formats vidéo du fichier principal lus dans l'état initial de la page.
  final List<DeviationVideo> videos;

  /// Le fichier principal est réservé aux connectés (souvent une vidéo
  /// mature) : il faut relire la page avec les cookies de session.
  final bool mainLocked;

  bool get isEmpty =>
      stack.isEmpty &&
      description.isEmpty &&
      additionalCount == 0 &&
      videos.isEmpty;
}

/// Extrait les fichiers supplémentaires et la description de la page
/// publique. L'API OAuth ne renvoie que le premier fichier et pas le texte de
/// l'artiste.
DeviationPageData parseDeviationPage(String html, Deviation parent) {
  final state = _initialState(html);
  if (state != null) {
    final extended = _extendedDeviation(state);
    if (extended != null) {
      final rawMedia = extended['additionalMedia'];
      final stack = <Deviation>[];
      var locked = 0;

      if (rawMedia is List) {
        for (var index = 0; index < rawMedia.length; index++) {
          final item = _fromAdditional(rawMedia[index], parent, index);
          if (item != null) {
            stack.add(item);
          } else if (_hasBlurredMedia(rawMedia[index])) {
            locked++;
          }
        }
      }

      final main = _mainDeviation(state);
      final media = main == null ? null : DeviationMedia.tryParse(main['media']);
      final videos = videosFromMedia(media);
      final declaredVideo = main != null &&
          (main['isVideo'] == true ||
              main['type'] == 'video' ||
              main['type'] == 'film' ||
              main['filetype'] == 'video');
      final mainLocked = declaredVideo && videos.isEmpty;

      return DeviationPageData(
        stack: stack,
        description: _description(extended),
        additionalCount: rawMedia is List ? rawMedia.length : 0,
        lockedCount: locked,
        videos: videos,
        mainLocked: mainLocked,
      );
    }
  }

  // Certaines pages n'exposent pas d'état initial complet : on retombe sur
  // l'ancien tableau `additionalMedia` échappé dans le HTML.
  return DeviationPageData(stack: _legacyAdditionalMedia(html, parent));
}

/// Compatibilité avec l'ancien nom : renvoie uniquement la pile.
List<Deviation> parseAdditionalMedia(String html, Deviation parent) =>
    parseDeviationPage(html, parent).stack;

/// UUID de la deviation décrite par la page publique. Les liens partagés ne
/// contiennent que l'id numérique, alors que l'API OAuth attend l'UUID.
String? parseDeviationUuid(String html) {
  final state = _initialState(html);
  if (state == null) return null;
  final extended = _extendedDeviation(state);
  if (extended == null) return null;
  final uuid = extended['deviationUuid'];
  return uuid is String && uuid.isNotEmpty ? uuid : null;
}

/// Décode `window.__INITIAL_STATE__ = JSON.parse("…")`.
///
/// Le JSON est encodé dans une chaîne JavaScript, elle-même échappée. On
/// décode la chaîne littérale, puis son contenu. Certaines pages contiennent
/// `\'`, qui n'est pas un échappement JSON valide : on le normalise avant.
Map<String, dynamic>? _initialState(String html) {
  const marker = 'window.__INITIAL_STATE__ = JSON.parse("';
  final start = html.indexOf(marker);
  if (start < 0) return null;

  final literalStart = start + marker.length;
  final end = _stringEnd(html, literalStart);
  if (end < 0) return null;

  final literal = html.substring(literalStart, end).replaceAll(r"\'", "'");
  try {
    final inner = jsonDecode('"$literal"');
    if (inner is! String) return null;
    final state = jsonDecode(inner);
    return state is Map<String, dynamic> ? state : null;
  } on FormatException {
    return null;
  }
}

/// Position du guillemet fermant d'une chaîne JSON, en ignorant les `\"`.
int _stringEnd(String source, int start) {
  var escaped = false;
  for (var index = start; index < source.length; index++) {
    final char = source[index];
    if (escaped) {
      escaped = false;
      continue;
    }
    if (char == '\\') {
      escaped = true;
      continue;
    }
    if (char == '"') return index;
  }
  return -1;
}

Map? _mainDeviation(Map<String, dynamic> state) {
  final entities = state['@@entities'];
  if (entities is! Map) return null;
  final deviations = entities['deviation'];
  if (deviations is! Map) return null;
  for (final value in deviations.values) {
    if (value is Map) return value;
  }
  return null;
}

Map? _extendedDeviation(Map<String, dynamic> state) {
  final entities = state['@@entities'];
  if (entities is! Map) return null;
  final extended = entities['deviationExtended'];
  if (extended is! Map) return null;
  for (final value in extended.values) {
    if (value is Map) return value;
  }
  return null;
}

Description _description(Map extended) {
  final raw = extended['descriptionText'];
  if (raw is! Map) return Description.empty;

  final html = raw['html'];
  if (html is Map && html['type'] == 'tiptap') {
    final markup = html['markup'];
    final description = parseDescriptionMarkup(
      markup is String ? markup : null,
    );
    if (!description.isEmpty) return description;
  }

  final excerpt = raw['excerpt'];
  return descriptionFromText(excerpt is String ? excerpt : null);
}

bool _hasBlurredMedia(Object? raw) {
  if (raw is! Map) return false;
  final media = raw['media'];
  if (media is! Map) return false;
  final types = media['types'];
  if (types is! List) return false;
  return types.any(
    (type) =>
        type is Map &&
        _isBlurred(type['c'] is String ? type['c'] as String : null),
  );
}

List<Deviation> _legacyAdditionalMedia(String html, Deviation parent) {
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

  final videos = videosFromMedia(media, width: width, height: height);

  // Une partie des publications n'expose que des aperçus floutés aux clients
  // anonymes (transformation `blur_N`). Mieux vaut ne pas montrer de pile du
  // tout que d'afficher des images volontairement illisibles.
  final full = _sharpUrl(media, const ['original', 'fullview', 'preview']);
  final preview = _sharpUrl(media, const ['preview', 'fullview', 'original']);
  final thumb = _sharpUrl(media, const [
    '300W',
    '375W',
    '400T',
    'preview',
    'fullview',
  ]);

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
