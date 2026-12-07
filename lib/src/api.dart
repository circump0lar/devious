import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

const apiBase = 'https://www.deviantart.com/api/v1/oauth2';
const userAgent = 'Devious/1.0 (Android; third-party DeviantArt client)';

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);

  final String message;
  final int status;

  @override
  String toString() => message;
}

class DeviantArtApi {
  DeviantArtApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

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

  DeviationPage _page(Map<String, dynamic> payload) {
    final rawResults = payload['results'];
    final items = rawResults is List
        ? rawResults.map(Deviation.tryParse).whereType<Deviation>().toList(growable: false)
        : const <Deviation>[];
    final nextOffset = payload['next_offset'];

    return DeviationPage(
      items: items,
      hasMore: payload['has_more'] == true,
      nextOffset: nextOffset is int ? nextOffset : items.length,
    );
  }

  Future<DeviationPage> browse(
    String kind, {
    required String token,
    int offset = 0,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/browse/$kind',
      {'offset': '$offset', 'limit': '$limit'},
      token,
    );
    return _page(payload);
  }

  /// Fil des deviants que je suis (`/browse/deviantsyouwatch`).
  Future<DeviationPage> browseWatched({
    required String token,
    int offset = 0,
    int limit = 24,
  }) =>
      browse('deviantsyouwatch', token: token, offset: offset, limit: limit);

  Future<DeviationPage> browseTag(
    String tag, {
    required String token,
    int offset = 0,
    int limit = 24,
  }) async {
    final payload = await _get(
      '/browse/tags',
      {'tag': tag, 'offset': '$offset', 'limit': '$limit'},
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
  }) async {
    final payload = await _get(
      '/gallery/all',
      {
        if (username != null && username.isNotEmpty) 'username': username,
        'offset': '$offset',
        'limit': '$limit',
        'mature_content': 'true',
      },
      token,
    );
    return _page(payload);
  }

  Future<Deviation> deviation(String id, {required String token}) async {
    final payload = await _get(
      '/deviation/${Uri.encodeComponent(id)}',
      const {},
      token,
    );
    final deviation = Deviation.tryParse(payload);
    if (deviation == null) {
      throw ApiException('Deviation introuvable.');
    }
    return deviation;
  }

  /// Ajoute aux favoris. Renvoie le nouveau total de favoris.
  Future<int> fave(String deviationId, {required String token}) async {
    final payload = await _post(
      '/collections/fave',
      {'deviationid': deviationId},
      token,
    );
    final favourites = payload['favourites'];
    return favourites is int ? favourites : 0;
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

  void dispose() => _client.close();
}
