import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'stack.dart';

const apiBase = 'https://www.deviantart.com/api/v1/oauth2';
const userAgent = 'Devious/1.2 (Android; third-party DeviantArt client)';

typedef WebSessionProvider = Future<String?> Function();

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);

  final String message;
  final int status;

  @override
  String toString() => message;
}

class DeviantArtApi {
  DeviantArtApi({http.Client? client, WebSessionProvider? webSession})
      : _client = client ?? http.Client(),
        _sessionProvider = webSession;

  final http.Client _client;
  final WebSessionProvider? _sessionProvider;

  /// Pages déjà résolues pendant la session (une par deviation) : fichiers
  /// supplémentaires et description de l'artiste.
  final Map<String, DeviationPageData> _pages = {};

  /// URL publique → UUID, pour ouvrir un lien partagé sans repasser par le
  /// navigateur.
  final Map<String, String> _resolvedUuids = {};

  Map<String, String> _headers(String token) => {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'User-Agent': userAgent,
      };

  Uri _uri(String path, Map<String, String> query) =>
      Uri.parse('$apiBase$path').replace(queryParameters: query);

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode == 401) {
      throw ApiException('Session expirée, reconnecte-toi.', 401);
    }

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException('Réponse illisible de DeviantArt.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException('Réponse inattendue de DeviantArt.');
    }

    final errorCode = decoded['error_code'];
    if (errorCode is int && errorCode != 0) {
      throw ApiException(
        decoded['error_description'] as String? ?? 'Erreur API $errorCode.',
        response.statusCode,
      );
    }
    if (response.statusCode != 200) {
      throw ApiException(
        decoded['error_description'] as String? ??
            'DeviantArt a répondu ${response.statusCode}.',
        response.statusCode,
      );
    }

    return decoded;
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
    String token,
  ) async {
    final http.Response response;
    try {
      response = await _client.get(_uri(path, query), headers: _headers(token));
    } on Exception {
      throw ApiException('Impossible de joindre DeviantArt. Vérifie ta connexion.');
    }
    return _decode(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
    String token,
  ) async {
    final http.Response response;
    try {
      response = await _client.post(
        Uri.parse('$apiBase$path'),
        headers: _headers(token),
        body: body,
      );
    } on Exception {
      throw ApiException('Impossible de joindre DeviantArt. Vérifie ta connexion.');
    }
    return _decode(response);
  }

  Future<Map<String, dynamic>> _delete(String path, String token) async {
    final http.Response response;
    try {
      response = await _client.delete(
        Uri.parse('$apiBase$path'),
        headers: _headers(token),
      );
    } on Exception {
      throw ApiException('Impossible de joindre DeviantArt. Vérifie ta connexion.');
    }
    return _decode(response);
  }

  static List<T> _list<T>(Object? raw, T? Function(Object?) parse) => raw is List
      ? raw.map(parse).whereType<T>().toList(growable: false)
      : const [];

  DeviationPage _page(Map<String, dynamic> payload) {
    final items = _list(payload['results'], Deviation.tryParse);
    final nextOffset = payload['next_offset'];

    return DeviationPage(
      items: items,
      hasMore: payload['has_more'] == true,
      nextOffset: nextOffset is int ? nextOffset : items.length,
    );
  }

  Map<String, String> _paging(
    int offset,
    int limit, {
    bool? mature,
  }) =>
      {
        'offset': '$offset',
        'limit': '$limit',
        if (mature != null) 'mature_content': mature ? 'true' : 'false',
      };

  // --- flux ---------------------------------------------------------------

  Future<DeviationPage> browse(
    String kind, {
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/browse/$kind',
      _paging(offset, limit, mature: mature),
      token,
    );
    return _page(payload);
  }

  /// Fil des deviants que je suis (`/browse/deviantsyouwatch`).
  Future<DeviationPage> browseWatched({
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) =>
      browse(
        'deviantsyouwatch',
        token: token,
        offset: offset,
        limit: limit,
        mature: mature,
      );

  /// Recherche de deviations par mot-clé (endpoint `/browse/home?q=`).
  Future<DeviationPage> searchDeviations(
    String query, {
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/browse/home',
      {
        'q': query,
        ..._paging(offset, limit, mature: mature),
      },
      token,
    );
    return _page(payload);
  }

  Future<DeviationPage> browseTag(
    String tag, {
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/browse/tags',
      {'tag': tag, ..._paging(offset, limit, mature: mature)},
      token,
    );
    return _page(payload);
  }

  /// Galerie d'un deviant ; sans `username`, la galerie du compte connecté.
  Future<DeviationPage> gallery(
    String? username, {
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/gallery/all',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        ..._paging(offset, limit, mature: mature),
      },
      token,
    );
    return _page(payload);
  }

  Future<DeviationPage> galleryFolder(
    String folderId, {
    String? username,
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/gallery/${Uri.encodeComponent(folderId)}',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        ..._paging(offset, limit, mature: mature),
      },
      token,
    );
    return _page(payload);
  }

  Future<List<FolderSummary>> galleryFolders(
    String? username, {
    required String token,
  }) async {
    final payload = await _get(
      '/gallery/folders',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        'calculate_size': 'true',
        'filter_empty_folder': 'false',
        'offset': '0',
        'limit': '50',
      },
      token,
    );
    return _list(payload['results'], FolderSummary.tryParse);
  }

  // --- favoris ------------------------------------------------------------

  Future<DeviationPage> collection(
    String? username, {
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/collections/all',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        ..._paging(offset, limit, mature: mature),
      },
      token,
    );
    return _page(payload);
  }

  Future<DeviationPage> collectionFolder(
    String folderId, {
    String? username,
    required String token,
    int offset = 0,
    int limit = 24,
    bool mature = false,
  }) async {
    final payload = await _get(
      '/collections/${Uri.encodeComponent(folderId)}',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        ..._paging(offset, limit, mature: mature),
      },
      token,
    );
    return _page(payload);
  }

  Future<List<FolderSummary>> collectionFolders(
    String? username, {
    required String token,
  }) async {
    final payload = await _get(
      '/collections/folders',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        'calculate_size': 'true',
        'offset': '0',
        'limit': '50',
      },
      token,
    );
    return _list(payload['results'], FolderSummary.tryParse);
  }

  /// Dossiers dans lesquels cette deviation est déjà en favori.
  Future<List<FolderSummary>> favouriteFolders(
    String deviationId, {
    required String token,
  }) async {
    final payload = await _get(
      '/deviation/metadata',
      {
        'deviationids[]': deviationId,
        'ext_collection': 'true',
        'mature_content': 'true',
      },
      token,
    );
    final metadata = payload['metadata'];
    if (metadata is! List || metadata.isEmpty) return const [];
    final first = metadata.first;
    if (first is! Map) return const [];
    return _list(first['collections'], FolderSummary.tryParse);
  }

  /// Déplace un favori d'un dossier vers un autre.
  Future<void> moveFave(
    String deviationId, {
    required String token,
    required String sourceFolderId,
    required String targetFolderId,
  }) async {
    await _post(
      '/collections/folders/move_deviations',
      {
        'source_folderid': sourceFolderId,
        'target_folderid': targetFolderId,
        'deviationids[]': deviationId,
      },
      token,
    );
  }

  /// Range un favori encore sans dossier dans un dossier de collection.
  Future<void> copyFaveToFolder(
    String deviationId, {
    required String token,
    required String targetFolderId,
  }) async {
    await _post(
      '/collections/folders/copy_deviations',
      {
        'target_folderid': targetFolderId,
        'deviationids[]': deviationId,
      },
      token,
    );
  }

  /// Ajoute aux favoris. Renvoie le nouveau total de favoris.
  Future<int> fave(
    String deviationId, {
    required String token,
    String? folderId,
  }) async {
    final payload = await _post(
      '/collections/fave',
      {
        'deviationid': deviationId,
        'folderid': ?folderId,
      },
      token,
    );
    final favourites = payload['favourites'];
    return favourites is int ? favourites : 0;
  }

  Future<void> unfave(
    String deviationId, {
    required String token,
    String? folderId,
  }) async {
    await _post(
      '/collections/unfave',
      {
        'deviationid': deviationId,
        'folderid': ?folderId,
      },
      token,
    );
  }

  // --- deviation ----------------------------------------------------------

  Future<Deviation> deviation(
    String id, {
    required String token,
    bool mature = true,
  }) async {
    final payload = await _get(
      '/deviation/${Uri.encodeComponent(id)}',
      {'mature_content': mature ? 'true' : 'false'},
      token,
    );
    final deviation = Deviation.tryParse(payload);
    if (deviation == null) {
      throw ApiException('Deviation introuvable.');
    }
    return deviation;
  }

  /// Fichiers supplémentaires et description lus dans la page publique.
  ///
  /// L'API OAuth ne renvoie que le premier fichier et pas le texte de
  /// l'artiste : on lit donc l'état initial embarqué dans la page, puis on
  /// réutilise l'objet `media` de chaque fichier (mêmes jetons).
  Future<DeviationPageData> pageData(Deviation deviation) async {
    final cached = _pages[deviation.id];
    if (cached != null) return cached;

    final pageUrl = deviation.url;
    if (pageUrl == null || pageUrl.isEmpty) {
      return const DeviationPageData();
    }

    final anonymousHtml = await _fetchPage(pageUrl);
    if (anonymousHtml == null) return const DeviationPageData();

    var data = parseDeviationPage(anonymousHtml, deviation);
    if ((data.lockedCount > 0 || data.mainLocked || data.isEmpty) &&
        _sessionProvider != null) {
      final cookies = await _readWebSession();
      if (cookies != null) {
        final authenticatedHtml = await _fetchPage(pageUrl, cookies: cookies);
        if (authenticatedHtml != null) {
          final authenticated = parseDeviationPage(
            authenticatedHtml,
            deviation,
          );
          if (authenticated.stack.length > data.stack.length ||
              authenticated.lockedCount < data.lockedCount ||
              authenticated.videos.length > data.videos.length ||
              (data.mainLocked && !authenticated.mainLocked) ||
              (data.isEmpty && !authenticated.isEmpty)) {
            data = authenticated;
          }
        }
      }
    }

    // Une page encore verrouillée n'est pas mise en cache : après une
    // reconnexion, la même deviation doit pouvoir être relue avec les cookies.
    if (!data.isEmpty && data.lockedCount == 0 && !data.mainLocked) {
      _pages[deviation.id] = data;
    }
    return data;
  }

  /// Résout l'UUID à partir d'un lien de deviation (qui ne contient souvent
  /// que l'id numérique). La page publique porte `deviationUuid`.
  Future<String?> resolveDeviationUuid(String pageUrl) async {
    final cached = _resolvedUuids[pageUrl];
    if (cached != null) return cached;

    var html = await _fetchPage(pageUrl);
    var uuid = html == null ? null : parseDeviationUuid(html);
    if (uuid == null) {
      final cookies = await _readWebSession();
      if (cookies != null) {
        html = await _fetchPage(pageUrl, cookies: cookies);
        uuid = html == null ? null : parseDeviationUuid(html);
      }
    }
    if (uuid != null) _resolvedUuids[pageUrl] = uuid;
    return uuid;
  }

  Future<String?> _fetchPage(String url, {String? cookies}) async {
    final http.Response response;
    try {
      response = await _client.get(
        Uri.parse(url),
        headers: {
          'User-Agent': userAgent,
          'Accept': 'text/html,application/xhtml+xml',
          'Accept-Language': 'en-US,en;q=0.9',
          if (cookies != null && cookies.isNotEmpty) 'Cookie': cookies,
        },
      ).timeout(const Duration(seconds: 20));
    } on Exception {
      return null;
    }
    if (response.statusCode != 200) return null;
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<String?> _readWebSession() async {
    try {
      final cookies = await _sessionProvider?.call();
      return cookies == null || cookies.isEmpty ? null : cookies;
    } on Exception {
      return null;
    }
  }

  /// Compatibilité : renvoie la deviation suivie de ses fichiers
  /// supplémentaires, ou directement `stack` quand l'API la fournit.
  Future<List<Deviation>> stack(Deviation deviation) async {
    if (deviation.stack.length > 1) return deviation.stack;
    final data = await pageData(deviation);
    if (data.stack.isEmpty) return const [];
    return [deviation, ...data.stack];
  }

  /// URL de l'original, uniquement si l'artiste autorise le téléchargement.
  Future<String?> downloadSource(String deviationId, {required String token}) async {
    final payload = await _get(
      '/deviation/download/${Uri.encodeComponent(deviationId)}',
      const {},
      token,
    );
    final src = payload['src'];
    return src is String && src.isNotEmpty ? src : null;
  }

  /// `/browse/morelikethis/preview` renvoie deux paquets : l'artiste et DA.
  Future<List<Deviation>> moreLikeThis(String seed, {required String token}) async {
    final payload = await _get(
      '/browse/morelikethis/preview',
      {'seed': seed},
      token,
    );

    final seen = <String>{};
    final result = <Deviation>[];
    for (final group in const ['more_from_artist', 'more_from_da']) {
      final block = payload[group];
      if (block is! Map) continue;
      for (final deviation in _list(block['deviations'], Deviation.tryParse)) {
        if (seen.add(deviation.id)) result.add(deviation);
      }
    }
    return result;
  }

  Future<List<CommentSummary>> comments(
    String deviationId, {
    required String token,
    int limit = 20,
  }) async {
    final payload = await _get(
      '/comments/${Uri.encodeComponent(deviationId)}',
      {'max_depth': '1', 'offset': '0', 'limit': '$limit'},
      token,
    );
    final thread = payload['thread'] ?? payload['results'];
    return _list(thread, CommentSummary.tryParse);
  }

  // --- utilisateurs -------------------------------------------------------

  /// `/user/whoami` renvoie l'utilisateur à la racine (le wrapper
  /// `{user, counts}` n'apparaît que sous `session`, avec `with_session=true`).
  Future<DeviationAuthor> whoami({required String token}) async {
    final payload = await _get('/user/whoami', const {}, token);
    final user = DeviationAuthor.tryParse(payload) ??
        DeviationAuthor.tryParse(payload['user']);
    if (user == null) {
      throw ApiException(
        'Profil illisible (champs reçus : ${payload.keys.join(', ')}).',
      );
    }
    return user;
  }

  Future<ProfileSummary> profile(String username, {required String token}) async {
    final payload = await _get(
      '/user/profile/${Uri.encodeComponent(username)}',
      const {},
      token,
    );
    final profile = ProfileSummary.tryParse(payload);
    if (profile == null) {
      throw ApiException('Profil indisponible.');
    }
    return profile;
  }

  Future<List<UserSummary>> friends(
    String username, {
    required String token,
    int offset = 0,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/user/friends/${Uri.encodeComponent(username)}',
      {'offset': '$offset', 'limit': '$limit'},
      token,
    );
    return _list(payload['results'], UserSummary.tryParse);
  }

  Future<List<UserSummary>> watchers(
    String username, {
    required String token,
    int offset = 0,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/user/watchers/${Uri.encodeComponent(username)}',
      {'offset': '$offset', 'limit': '$limit'},
      token,
    );
    return _list(payload['results'], UserSummary.tryParse);
  }

  Future<List<UserSummary>> searchUsers(
    String query, {
    required String token,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/user/friends/search',
      {'query': query, 'limit': '$limit'},
      token,
    );
    return _list(payload['results'], UserSummary.tryParse);
  }

  Future<void> watch(String username, {required String token}) async {
    await _post(
      '/user/friends/watch/${Uri.encodeComponent(username)}',
      {
        'watch[deviations]': 'true',
        'watch[journals]': 'true',
        'watch[forum_threads]': 'false',
        'watch[critiques]': 'false',
        'watch[scraps]': 'false',
        'watch[collections]': 'true',
        'watch[activity]': 'true',
      },
      token,
    );
  }

  Future<void> unwatch(String username, {required String token}) async {
    await _delete(
      '/user/friends/unwatch/${Uri.encodeComponent(username)}',
      token,
    );
  }

  // --- messages -----------------------------------------------------------

  /// `type` ∈ {comments, replies, activity}. Demande le scope `message`.
  Future<List<MessageSummary>> messages(
    String type, {
    required String token,
    int offset = 0,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/messages/feedback',
      {'type': type, 'offset': '$offset', 'limit': '$limit'},
      token,
    );
    return _list(payload['results'], MessageSummary.tryParse);
  }

  void dispose() => _client.close();
}
