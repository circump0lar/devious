int _int(Object? value) => value is int ? value : 0;

String? _string(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

bool _bool(Object? value) => value is bool && value;

class DeviationAuthor {
  const DeviationAuthor({
    required this.userId,
    required this.username,
    required this.userIcon,
  });

  final String userId;
  final String username;
  final String userIcon;

  static DeviationAuthor? tryParse(Object? json) {
    if (json is! Map) return null;
    final username = _string(json['username']);
    if (username == null) return null;
    return DeviationAuthor(
      userId: _string(json['userid']) ?? '',
      username: username,
      userIcon: _string(json['usericon']) ?? '',
    );
  }
}

class DeviationImage {
  const DeviationImage({
    required this.src,
    required this.width,
    required this.height,
  });

  final String src;
  final int width;
  final int height;

  static DeviationImage? tryParse(Object? json) {
    if (json is! Map) return null;
    final src = _string(json['src']);
    if (src == null) return null;
    return DeviationImage(
      src: src,
      width: _int(json['width']),
      height: _int(json['height']),
    );
  }
}

class DeviationMediaType {
  const DeviationMediaType({
    required this.type,
    this.transform,
    this.baseUrl,
    this.quality,
    this.duration,
    this.filesize,
    this.width,
    this.height,
    this.tokenIndex,
  });

  final String type;
  final String? transform;

  /// URL directe (`b`), utilisée par les formats vidéo.
  final String? baseUrl;
  final String? quality;
  final int? duration;
  final int? filesize;
  final int? width;
  final int? height;
  final int? tokenIndex;

  static DeviationMediaType? tryParse(Object? json) {
    if (json is! Map) return null;
    final type = _string(json['t']);
    if (type == null) return null;
    return DeviationMediaType(
      type: type,
      transform: json['c'] is String ? json['c'] as String : null,
      baseUrl: _string(json['b']),
      quality: _string(json['q']),
      duration: json['d'] is int ? json['d'] as int : null,
      filesize: json['f'] is int ? json['f'] as int : null,
      width: json['w'] is int ? json['w'] as int : null,
      height: json['h'] is int ? json['h'] as int : null,
      tokenIndex: json['r'] is int ? json['r'] as int : null,
    );
  }
}

class DeviationMedia {
  const DeviationMedia({
    required this.baseUri,
    required this.tokens,
    this.prettyName,
    this.types = const [],
  });

  final String? baseUri;
  final List<String> tokens;
  final String? prettyName;
  final List<DeviationMediaType> types;

  static DeviationMedia? tryParse(Object? json) {
    if (json is! Map) return null;
    final rawToken = json['token'];
    final tokens = rawToken is List
        ? rawToken.whereType<String>().toList(growable: false)
        : rawToken is String
            ? <String>[rawToken]
            : const <String>[];
    final rawTypes = json['types'];
    final types = rawTypes is List
        ? rawTypes
            .map(DeviationMediaType.tryParse)
            .whereType<DeviationMediaType>()
            .toList(growable: false)
        : const <DeviationMediaType>[];

    return DeviationMedia(
      baseUri: _string(json['baseUri']),
      tokens: tokens,
      prettyName: _string(json['prettyName']),
      types: types,
    );
  }
}

/// Fichier vidéo d'une deviation (`videos[]` dans l'API).
class DeviationVideo {
  const DeviationVideo({
    required this.src,
    this.quality,
    this.width = 0,
    this.height = 0,
    this.duration = 0,
    this.filesize = 0,
  });

  final String src;
  final String? quality;
  final int width;
  final int height;

  /// Durée en secondes.
  final int duration;
  final int filesize;

  static DeviationVideo? tryParse(Object? json) {
    if (json is! Map) return null;
    final src = _string(json['src']);
    if (src == null) return null;
    return DeviationVideo(
      src: src,
      quality: _string(json['quality']),
      width: _int(json['width']),
      height: _int(json['height']),
      duration: _int(json['duration']),
      filesize: _int(json['filesize']),
    );
  }
}

/// Formats vidéo portés par l'objet `media` (`types[].t == "video"`).
///
/// L'API expose parfois les qualités uniquement ici, sans `videos[]`
/// (notamment pour certains films matures) : on les convertit en fichiers
/// lisibles par le lecteur.
List<DeviationVideo> videosFromMedia(
  DeviationMedia? media, {
  int width = 0,
  int height = 0,
}) {
  if (media == null) return const [];
  final result = <DeviationVideo>[];
  final seen = <String>{};
  for (final type in media.types) {
    if (type.type != 'video') continue;
    final url = type.baseUrl;
    if (url == null || !url.startsWith('http')) continue;
    if (!seen.add(url)) continue;
    result.add(
      DeviationVideo(
        src: url,
        quality: type.quality,
        width: type.width ?? width,
        height: type.height ?? height,
        duration: type.duration ?? 0,
        filesize: type.filesize ?? 0,
      ),
    );
  }
  return result;
}

class Deviation {
  const Deviation({
    required this.id,
    required this.title,
    this.type,
    this.url,
    this.categoryPath,
    this.author,
    this.comments = 0,
    this.favourites = 0,
    this.views = 0,
    this.publishedTime,
    this.isMature = false,
    this.isDownloadable = false,
    this.isFavourited = false,
    this.excerpt,
    this.thumbs = const [],
    this.preview,
    this.content,
    this.socialPreview,
    this.media,
    this.videos = const [],
    this.stack = const [],
    this.stackId,
  });

  final String id;
  final String title;

  /// `image`, `literature`, `journal`, `status`, `collection`…
  final String? type;
  final String? url;
  final String? categoryPath;
  final DeviationAuthor? author;
  final int comments;
  final int favourites;
  final int views;
  final String? publishedTime;
  final bool isMature;
  final bool isDownloadable;
  final bool isFavourited;
  final String? excerpt;
  final List<DeviationImage> thumbs;
  final DeviationImage? preview;
  final DeviationImage? content;
  final DeviationImage? socialPreview;
  final DeviationMedia? media;

  /// Fichiers vidéo de la submission (souvent plusieurs qualités).
  final List<DeviationVideo> videos;

  /// Deviations regroupées en pile par l'artiste (upload groupé).
  final List<Deviation> stack;

  final String? stackId;

  /// Une deviation vidéo n'a pas d'image plein format à afficher.
  bool get isVideo =>
      videos.isNotEmpty || type == 'video' || type == 'film';

  /// Copie la deviation avec les fichiers vidéo résolus depuis la page
  /// publique quand l'API n'a pas fourni d'URL lisible.
  Deviation withVideos(List<DeviationVideo> videos) => Deviation(
        id: id,
        title: title,
        type: type,
        url: url,
        categoryPath: categoryPath,
        author: author,
        comments: comments,
        favourites: favourites,
        views: views,
        publishedTime: publishedTime,
        isMature: isMature,
        isDownloadable: isDownloadable,
        isFavourited: isFavourited,
        excerpt: excerpt,
        thumbs: thumbs,
        preview: preview,
        content: content,
        socialPreview: socialPreview,
        media: media,
        videos: videos,
        stack: stack,
        stackId: stackId,
      );

  /// Plusieurs images/vidéos dans la même publication.
  bool get isStack => stack.length > 1;

  static List<Deviation> _parseStack(Object? raw) {
    Object? list = raw;
    if (raw is Map) list = raw['deviations'] ?? raw['results'] ?? raw['items'];
    if (list is! List) return const [];
    return list.map(Deviation.tryParse).whereType<Deviation>().toList(
          growable: false,
        );
  }

  static Deviation? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _string(json['deviationid']);
    if (id == null) return null;

    final stats = json['stats'];
    final rawThumbs = json['thumbs'];
    final thumbs = rawThumbs is List
        ? rawThumbs
            .map(DeviationImage.tryParse)
            .whereType<DeviationImage>()
            .toList(growable: false)
        : const <DeviationImage>[];
    final media = DeviationMedia.tryParse(json['media']);
    final rawVideos = json['videos'];
    final apiVideos = rawVideos is List
        ? rawVideos
            .map(DeviationVideo.tryParse)
            .whereType<DeviationVideo>()
            .toList(growable: false)
        : const <DeviationVideo>[];
    final videos = <DeviationVideo>[];
    final seenVideos = <String>{};
    for (final video in [...apiVideos, ...videosFromMedia(media)]) {
      if (seenVideos.add(video.src)) videos.add(video);
    }
    final stack = _parseStack(json['stack']);
    final rawStackId = json['stackid'] ?? json['stack_id'];

    return Deviation(
      id: id,
      title: _string(json['title']) ?? 'Sans titre',
      type: _string(json['type']),
      url: _string(json['url']),
      categoryPath: _string(json['category_path']),
      author: DeviationAuthor.tryParse(json['author']),
      comments: stats is Map ? _int(stats['comments']) : 0,
      favourites: stats is Map ? _int(stats['favourites']) : 0,
      views: stats is Map ? _int(stats['views']) : 0,
      publishedTime: _string(json['published_time']),
      isMature: _bool(json['is_mature']),
      isDownloadable: _bool(json['is_downloadable']),
      isFavourited: _bool(json['is_favourited']),
      excerpt: _string(json['excerpt']),
      thumbs: thumbs,
      preview: DeviationImage.tryParse(json['preview']),
      content: DeviationImage.tryParse(json['content']),
      socialPreview: DeviationImage.tryParse(json['social_preview']),
      media: media,
      videos: videos,
      stack: stack,
      stackId: rawStackId is String && rawStackId.isNotEmpty ? rawStackId : null,
    );
  }
}

class DeviationPage {
  const DeviationPage({
    required this.items,
    required this.hasMore,
    required this.nextOffset,
  });

  final List<Deviation> items;
  final bool hasMore;
  final int nextOffset;
}

/// Dossier de galerie ou de collection.
class FolderSummary {
  const FolderSummary({
    required this.id,
    required this.name,
    this.size = 0,
  });

  final String id;
  final String name;
  final int size;

  static FolderSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _string(json['folderid']) ?? _string(json['id']);
    if (id == null) return null;
    return FolderSummary(
      id: id,
      name: _string(json['name']) ?? id,
      size: _int(json['size']),
    );
  }
}

class UserSummary {
  const UserSummary({
    required this.username,
    this.userId = '',
    this.userIcon = '',
    this.isWatching = false,
    this.tagline,
  });

  final String username;
  final String userId;
  final String userIcon;
  final bool isWatching;
  final String? tagline;

  static UserSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final username = _string(json['username']);
    if (username == null) return null;
    return UserSummary(
      username: username,
      userId: _string(json['userid']) ?? '',
      userIcon: _string(json['usericon']) ?? '',
      isWatching: _bool(json['is_watching']),
      tagline: _string(json['tagline']),
    );
  }
}

class ProfileSummary {
  const ProfileSummary({
    required this.username,
    this.userIcon = '',
    this.realName,
    this.tagline,
    this.bio,
    this.location,
    this.website,
    this.joined,
    this.watchers = 0,
    this.friends = 0,
    this.isWatching = false,
  });

  final String username;
  final String userIcon;
  final String? realName;
  final String? tagline;
  final String? bio;
  final String? location;
  final String? website;
  final String? joined;
  final int watchers;
  final int friends;
  final bool isWatching;

  static ProfileSummary? tryParse(Object? payload) {
    if (payload is! Map) return null;
    final user = payload['user'] is Map ? payload['user'] as Map : payload;
    final username = _string(user['username']);
    if (username == null) return null;

    final stats = payload['stats'] is Map ? payload['stats'] as Map : const {};
    final details =
        user['details'] is Map ? user['details'] as Map : const {};

    return ProfileSummary(
      username: username,
      userIcon: _string(user['usericon']) ?? '',
      realName: _string(user['real_name']),
      tagline: _string(user['tagline']),
      bio: _string(user['bio']),
      location: _string(user['location']),
      website: _string(user['website']) ?? _string(details['website']),
      joined: _string(user['joindate']) ?? _string(details['joindate']),
      watchers: _int(stats['watchers']),
      friends: _int(stats['friends']),
      isWatching: _bool(user['is_watching']),
    );
  }
}

class CommentSummary {
  const CommentSummary({
    required this.id,
    required this.body,
    this.author,
    this.date,
    this.replies = const [],
  });

  final String id;
  final String body;
  final DeviationAuthor? author;
  final String? date;
  final List<CommentSummary> replies;

  static CommentSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _string(json['commentid']);
    if (id == null) return null;
    final rawReplies = json['replies'];
    final replies = rawReplies is List
        ? rawReplies
            .map(CommentSummary.tryParse)
            .whereType<CommentSummary>()
            .toList(growable: false)
        : const <CommentSummary>[];
    return CommentSummary(
      id: id,
      body: _string(json['body']) ?? '',
      author: DeviationAuthor.tryParse(json['author']),
      date: _string(json['datetime']) ?? _string(json['posted']),
      replies: replies,
    );
  }
}

class MessageSummary {
  const MessageSummary({
    required this.id,
    required this.kind,
    this.subject,
    this.body,
    this.author,
    this.date,
    this.isNew = false,
  });

  final String id;
  final String kind;
  final String? subject;
  final String? body;
  final String? author;
  final String? date;
  final bool isNew;

  static MessageSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _string(json['messageid']) ??
        _string(json['stackid']) ??
        _string(json['id']);
    if (id == null) return null;

    final author = json['author'] is Map
        ? json['author'] as Map
        : (json['from'] is Map ? json['from'] as Map : null);

    return MessageSummary(
      id: id,
      kind: _string(json['type']) ?? '',
      subject: _string(json['subject']) ?? _string(json['title']),
      body: _string(json['body']) ?? _string(json['excerpt']),
      author: author == null ? null : _string(author['username']),
      date: _string(json['datetime']) ?? _string(json['posted']),
      isNew: _bool(json['is_new']) || _bool(json['new']),
    );
  }
}
