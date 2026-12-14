import 'dart:convert';

import 'media.dart';
import 'models.dart';

/// Description d'une deviation, convertie depuis le JSON Tiptap (ProseMirror)
/// embarqué dans la page publique.
class Description {
  const Description(this.blocks);

  static const empty = Description(<DescriptionBlock>[]);

  final List<DescriptionBlock> blocks;

  bool get isEmpty => blocks.isEmpty;

  bool get hasImages => blocks.any((block) => block is DescriptionImage);

  bool get hasMatureImages => blocks.any(
    (block) =>
        block is DescriptionImage && (block.deviation?.isMature ?? false),
  );
}

sealed class DescriptionBlock {
  const DescriptionBlock();
}

/// Paragraphe (ou élément de liste) avec ses segments de texte et de lien.
final class DescriptionParagraph extends DescriptionBlock {
  const DescriptionParagraph(this.runs);

  final List<DescriptionRun> runs;
}

/// Image intégrée à la description : soit une deviation embarquée (avec son
/// objet `media` et son jeton), soit une URL directe.
final class DescriptionImage extends DescriptionBlock {
  const DescriptionImage({this.deviation, this.url, this.alt});

  final Deviation? deviation;
  final String? url;
  final String? alt;
}

class DescriptionRun {
  const DescriptionRun(this.text, {this.href});

  final String text;
  final String? href;
}

/// Lit le `markup` Tiptap d'une description. Les blocs non reconnus sont
/// parcourus récursivement pour ne pas perdre leur texte.
Description parseDescriptionMarkup(String? markup) {
  if (markup == null || markup.trim().isEmpty) return Description.empty;

  Object? decoded;
  try {
    decoded = jsonDecode(markup);
  } on FormatException {
    return Description.empty;
  }
  if (decoded is! Map) return Description.empty;

  final document = decoded['document'];
  if (document is! Map) return Description.empty;
  final content = document['content'];
  if (content is! List) return Description.empty;

  final blocks = <DescriptionBlock>[];
  for (final node in content) {
    _parseNode(node, blocks);
  }
  return Description(List.unmodifiable(blocks));
}

/// Replie du texte brut (l'`excerpt` de la page) quand le markup manque.
Description descriptionFromText(String? text) {
  final normalized = text?.trim();
  if (normalized == null || normalized.isEmpty) return Description.empty;
  return Description([
    DescriptionParagraph([DescriptionRun(normalized)]),
  ]);
}

void _parseNode(Object? node, List<DescriptionBlock> blocks) {
  if (node is! Map) return;
  final type = node['type'];

  if (type == 'paragraph' || type == 'heading') {
    final runs = _parseRuns(node['content']);
    if (_hasText(runs)) blocks.add(DescriptionParagraph(runs));
    return;
  }

  if (type == 'bulletList' || type == 'orderedList') {
    final items = node['content'];
    if (items is! List) return;
    var number = 1;
    for (final item in items) {
      if (item is! Map) continue;
      final children = item['content'];
      if (children is! List) continue;
      final runs = <DescriptionRun>[];
      for (final child in children) {
        if (child is Map &&
            (child['type'] == 'paragraph' || child['type'] == 'heading')) {
          runs.addAll(_parseRuns(child['content']));
        }
      }
      if (!_hasText(runs)) continue;
      final prefix = type == 'orderedList' ? '${number++}. ' : '• ';
      blocks.add(DescriptionParagraph([DescriptionRun(prefix), ...runs]));
    }
    return;
  }

  if (type == 'blockquote') {
    final children = node['content'];
    if (children is List) {
      for (final child in children) {
        _parseNode(child, blocks);
      }
    }
    return;
  }

  if (type == 'da-deviation') {
    final attrs = node['attrs'];
    final deviation = attrs is Map
        ? _embeddedDeviation(attrs['deviation'])
        : null;
    if (deviation != null) {
      blocks.add(DescriptionImage(deviation: deviation));
    }
    return;
  }

  if (type == 'image') {
    final attrs = node['attrs'];
    if (attrs is Map) {
      final src = attrs['src'];
      if (src is String && src.isNotEmpty) {
        blocks.add(
          DescriptionImage(
            url: src,
            alt: attrs['alt'] is String ? attrs['alt'] as String : null,
          ),
        );
      }
    }
    return;
  }

  // Lists, citations, etc. : on ne perd pas le texte des enfants.
  final children = node['content'];
  if (children is List) {
    for (final child in children) {
      _parseNode(child, blocks);
    }
  }
}

List<DescriptionRun> _parseRuns(Object? raw) {
  if (raw is! List) return const [];
  final runs = <DescriptionRun>[];
  for (final node in raw) {
    if (node is! Map) continue;
    final type = node['type'];

    if (type == 'text') {
      final text = node['text'];
      if (text is String && text.isNotEmpty) {
        runs.add(DescriptionRun(text, href: _linkHref(node['marks'])));
      }
    } else if (type == 'hardBreak') {
      runs.add(const DescriptionRun('\n'));
    } else if (type == 'mention') {
      final attrs = node['attrs'];
      final name = attrs is Map ? attrs['username'] ?? attrs['id'] : null;
      if (name is String && name.isNotEmpty) {
        runs.add(DescriptionRun('@$name'));
      }
    } else if (type == 'da-emote') {
      final attrs = node['attrs'];
      final emote = attrs is Map ? attrs['data-emote'] : null;
      if (emote is String && emote.isNotEmpty) {
        runs.add(DescriptionRun(emote));
      }
    } else {
      final children = node['content'];
      if (children is List) runs.addAll(_parseRuns(children));
    }
  }
  return runs;
}

bool _hasText(List<DescriptionRun> runs) =>
    runs.any((run) => run.text.trim().isNotEmpty);

String? _linkHref(Object? marks) {
  if (marks is! List) return null;
  for (final mark in marks) {
    if (mark is! Map || mark['type'] != 'link') continue;
    final attrs = mark['attrs'];
    if (attrs is Map) {
      final href = attrs['href'];
      if (href is String && href.isNotEmpty) return href;
    }
  }
  return null;
}

Deviation? _embeddedDeviation(Object? raw) {
  if (raw is! Map) return null;
  final rawId = raw['deviationId'] ?? raw['deviationid'];
  final id = rawId is int
      ? '$rawId'
      : rawId is String && rawId.isNotEmpty
      ? rawId
      : null;
  if (id == null) return null;

  final media = DeviationMedia.tryParse(raw['media']);
  final width = _int(raw['width']) > 0
      ? _int(raw['width'])
      : _mediaSize(media, const ['fullview', 'preview'], width: true);
  final height = _int(raw['height']) > 0
      ? _int(raw['height'])
      : _mediaSize(media, const ['fullview', 'preview'], width: false);

  final full = media == null
      ? null
      : buildMediaUrl(media, const ['fullview', 'original']);
  final preview = media == null
      ? null
      : buildMediaUrl(media, const ['preview', '375W', 'fullview']);
  final thumb = media == null
      ? null
      : buildMediaUrl(media, const ['300W', '375W', 'preview']);
  final videos = _videos(media, width, height);

  DeviationAuthor? author;
  final rawAuthor = raw['author'];
  if (rawAuthor is Map) {
    final username = rawAuthor['username'];
    if (username is String && username.isNotEmpty) {
      author = DeviationAuthor(
        userId: '${rawAuthor['userId'] ?? rawAuthor['userid'] ?? ''}',
        username: username,
        userIcon: rawAuthor['usericon'] is String
            ? rawAuthor['usericon'] as String
            : '',
      );
    }
  }

  final title = raw['title'];
  return Deviation(
    id: id,
    title: title is String && title.isNotEmpty ? title : '—',
    type: videos.isNotEmpty ? 'video' : 'image',
    url: raw['url'] is String ? raw['url'] as String : null,
    author: author,
    isMature: raw['isMature'] == true || raw['is_mature'] == true,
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

int _int(Object? value) => value is int ? value : 0;

int _mediaSize(
  DeviationMedia? media,
  List<String> types, {
  required bool width,
}) {
  if (media == null) return 0;
  for (final name in types) {
    for (final type in media.types) {
      if (type.type != name) continue;
      final value = width ? type.width : type.height;
      if (value != null && value > 0) return value;
    }
  }
  return 0;
}

List<DeviationVideo> _videos(DeviationMedia? media, int width, int height) {
  if (media == null) return const [];
  final formats =
      media.types
          .where(
            (type) =>
                type.type == 'video' &&
                type.baseUrl != null &&
                type.baseUrl!.startsWith('http'),
          )
          .toList(growable: false)
        ..sort((a, b) => (a.width ?? 0).compareTo(b.width ?? 0));
  if (formats.isEmpty) return const [];

  final best = formats.last;
  return [
    DeviationVideo(
      src: best.baseUrl!,
      quality: best.quality,
      width: best.width ?? width,
      height: best.height ?? height,
      duration: best.duration ?? 0,
    ),
  ];
}
