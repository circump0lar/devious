import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'media.dart';
import 'models.dart';

/// Une image gardée hors-ligne, telle qu'affichée dans le coffre.
class VaultItem {
  const VaultItem({
    required this.deviationId,
    required this.title,
    required this.author,
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.savedAt,
  });

  final String deviationId;
  final String title;
  final String author;
  final String imageUrl;
  final int width;
  final int height;
  final DateTime savedAt;

  Map<String, Object?> toJson() => {
        'deviationid': deviationId,
        'title': title,
        'author': author,
        'image': imageUrl,
        'width': width,
        'height': height,
        'saved_at': savedAt.toIso8601String(),
      };

  static VaultItem? tryParse(Object? json, {required String fallbackId}) {
    if (json is! Map) return null;
    final id = json['deviationid'];
    final saved = json['saved_at'];
    return VaultItem(
      deviationId: id is String && id.isNotEmpty ? id : fallbackId,
      title: json['title'] is String ? json['title'] as String : '',
      author: json['author'] is String ? json['author'] as String : '',
      imageUrl: json['image'] is String ? json['image'] as String : '',
      width: json['width'] is int ? json['width'] as int : 0,
      height: json['height'] is int ? json['height'] as int : 0,
      savedAt: saved is String
          ? (DateTime.tryParse(saved) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Coffre local chiffré en AES-GCM.
///
/// Les fichiers vivent dans le répertoire de support privé de l'app, jamais
/// dans le MediaStore : la galerie du téléphone ne peut donc pas les indexer,
/// même sans chiffrement. La clé est conservée dans le Keystore Android via
/// `flutter_secure_storage`, pas dans les préférences de l'app.
class VaultStore {
  VaultStore._();

  static final VaultStore instance = VaultStore._();

  static const _keyName = 'devious.vault.key.v1';
  static const _ivLength = 16;

  /// En dessous de cette taille, chiffrer sur place coûte moins cher que de
  /// lancer un isolate. Au-dessus (une image), on sort du thread UI.
  static const _isolateThreshold = 32 * 1024;

  /// Une grille de coffre demande toutes ses images d'un coup : on limite le
  /// nombre de déchiffrements simultanés pour ne pas saturer la mémoire.
  static const _maxParallelCrypto = 2;
  static int _runningCrypto = 0;
  static final List<Completer<void>> _cryptoQueue = [];

  static const _storage = FlutterSecureStorage();

  String? _keyBase64;
  Directory? _directory;

  Future<String?> _key() async {
    final cached = _keyBase64;
    if (cached != null) return cached;

    try {
      var raw = await _storage.read(key: _keyName);
      if (raw == null || raw.isEmpty) {
        final bytes = List<int>.generate(32, (_) => _secure.nextInt(256));
        raw = base64Encode(bytes);
        await _storage.write(key: _keyName, value: raw);
      }
      return _keyBase64 = raw;
    } on Exception {
      return null;
    }
  }

  final _secure = Random.secure();

  /// Prépare la clé du Keystore et le dossier en tâche de fond : le premier
  /// enregistrement ou la première ouverture du coffre n'attend plus.
  Future<void> warmUp() async {
    await _key();
    await _dir();
  }

  Future<Directory?> _dir() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/vault');
      if (!await dir.exists()) await dir.create(recursive: true);
      return _directory = dir;
    } on Exception {
      return null;
    }
  }

  File _file(Directory dir, String id, String extension) =>
      File('${dir.path}/$id.$extension');

  static enc.Encrypter _encrypter(String keyBase64) => enc.Encrypter(
        enc.AES(enc.Key.fromBase64(keyBase64), mode: enc.AESMode.gcm),
      );

  /// Chiffrement pur, sans état : il peut tourner dans un isolate.
  static Uint8List _encryptSync(String keyBase64, Uint8List bytes) {
    final iv = enc.IV.fromSecureRandom(_ivLength);
    final encrypted = _encrypter(keyBase64).encryptBytes(bytes, iv: iv);
    final output = Uint8List(_ivLength + encrypted.bytes.length);
    output.setRange(0, _ivLength, iv.bytes);
    output.setRange(_ivLength, output.length, encrypted.bytes);
    return output;
  }

  static Uint8List? _decryptSync(String keyBase64, Uint8List raw) {
    if (raw.length <= _ivLength) return null;
    final iv = enc.IV(raw.sublist(0, _ivLength));
    final encrypted = enc.Encrypted(raw.sublist(_ivLength));
    return Uint8List.fromList(
      _encrypter(keyBase64).decryptBytes(encrypted, iv: iv),
    );
  }

  static Future<T> _cryptoJob<T>(Future<T> Function() job) async {
    if (_runningCrypto >= _maxParallelCrypto) {
      final wait = Completer<void>();
      _cryptoQueue.add(wait);
      await wait.future;
    }
    _runningCrypto++;
    try {
      return await job();
    } finally {
      _runningCrypto--;
      if (_cryptoQueue.isNotEmpty) _cryptoQueue.removeAt(0).complete();
    }
  }

  Future<void> _writeEncrypted(File file, String key, Uint8List bytes) async {
    final data = bytes.length < _isolateThreshold
        ? _encryptSync(key, bytes)
        : await _cryptoJob(() => Isolate.run(() => _encryptSync(key, bytes)));
    await file.writeAsBytes(data, flush: true);
  }

  Future<Uint8List?> _readEncrypted(File file, String key) async {
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsBytes();
      if (raw.length <= _ivLength) return null;
      return raw.length < _isolateThreshold
          ? _decryptSync(key, raw)
          : await _cryptoJob(() => Isolate.run(() => _decryptSync(key, raw)));
    } catch (_) {
      // Fichier corrompu, clé perdue ou mauvais format : on l'ignore plutôt
      // que de faire planter tout l'écran du coffre.
      return null;
    }
  }

  Future<bool> contains(String deviationId) async {
    final dir = await _dir();
    if (dir == null) return false;
    return await _file(dir, deviationId, 'meta').exists() &&
        await _file(dir, deviationId, 'image').exists();
  }

  Future<bool> save(Deviation deviation, Uint8List bytes) async {
    final key = await _key();
    final dir = await _dir();
    if (key == null || dir == null || bytes.isEmpty) return false;

    final source = deviation.content ?? deviation.preview;
    final item = VaultItem(
      deviationId: deviation.id,
      title: deviation.title,
      author: deviation.author?.username ?? '',
      imageUrl: deviationImageUrl(deviation, full: true) ?? '',
      width: source?.width ?? 0,
      height: source?.height ?? 0,
      savedAt: DateTime.now(),
    );

    try {
      await _writeEncrypted(
        _file(dir, deviation.id, 'image'),
        key,
        bytes,
      );
      await _writeEncrypted(
        _file(dir, deviation.id, 'meta'),
        key,
        utf8.encode(jsonEncode(item.toJson())),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<VaultItem>> list() async {
    final key = await _key();
    final dir = await _dir();
    if (key == null || dir == null) return const [];

    final items = <VaultItem>[];
    try {
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.meta')) continue;
        final name = entity.uri.pathSegments.last;
        final id = name.substring(0, name.length - '.meta'.length);
        if (!await _file(dir, id, 'image').exists()) continue;
        final raw = await _readEncrypted(entity, key);
        if (raw == null) continue;
        final item = VaultItem.tryParse(
          jsonDecode(utf8.decode(raw)),
          fallbackId: id,
        );
        if (item != null) items.add(item);
      }
    } catch (_) {
      return items;
    }
    items.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return items;
  }

  Future<Uint8List?> imageBytes(String deviationId) async {
    final key = await _key();
    final dir = await _dir();
    if (key == null || dir == null) return null;
    return _readEncrypted(_file(dir, deviationId, 'image'), key);
  }

  Future<void> remove(String deviationId) async {
    final dir = await _dir();
    if (dir == null) return;
    for (final extension in const ['image', 'meta']) {
      final file = _file(dir, deviationId, extension);
      try {
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        // Fichier déjà supprimé : rien à faire.
      }
    }
  }

  Future<void> clear() async {
    final dir = await _dir();
    if (dir == null) return;
    try {
      await for (final entity in dir.list()) {
        if (entity is File) await entity.delete();
      }
    } on FileSystemException {
      // Suppression partielle : le prochain list() ignorera les restes.
    }
  }

  Future<int> size() async {
    final dir = await _dir();
    if (dir == null) return 0;
    var total = 0;
    try {
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.image')) continue;
        total += await entity.length();
      }
    } on FileSystemException {
      // Fichier disparu : on garde le total déjà calculé.
    }
    return total;
  }
}
