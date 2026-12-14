import 'dart:convert';
import 'dart:io';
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
  static const _storage = FlutterSecureStorage();

  enc.Encrypter? _encrypter;
  Directory? _directory;

  Future<enc.Encrypter?> _crypto() async {
    final cached = _encrypter;
    if (cached != null) return cached;

    try {
      var raw = await _storage.read(key: _keyName);
      if (raw == null || raw.isEmpty) {
        final bytes = List<int>.generate(32, (_) => _secure.nextInt(256));
        raw = base64Encode(bytes);
        await _storage.write(key: _keyName, value: raw);
      }
      final key = enc.Key.fromBase64(raw);
      return _encrypter = enc.Encrypter(
        enc.AES(key, mode: enc.AESMode.gcm),
      );
    } on Exception {
      return null;
    }
  }

  final _secure = Random.secure();

  Future<Directory?> _dir() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/vault');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return _directory = dir;
    } on Exception {
      return null;
    }
  }

  File _file(Directory dir, String id, String extension) =>
      File('${dir.path}/$id.$extension');

  Future<void> _writeEncrypted(
    File file,
    enc.Encrypter crypto,
    List<int> bytes,
  ) async {
    final iv = enc.IV.fromSecureRandom(_ivLength);
    final encrypted = crypto.encryptBytes(bytes, iv: iv);
    final output = BytesBuilder(copy: false)
      ..add(iv.bytes)
      ..add(encrypted.bytes);
    await file.writeAsBytes(output.takeBytes(), flush: true);
  }

  Future<Uint8List?> _readEncrypted(File file, enc.Encrypter crypto) async {
    if (!file.existsSync()) return null;
    try {
      final raw = await file.readAsBytes();
      if (raw.length <= _ivLength) return null;
      final iv = enc.IV(raw.sublist(0, _ivLength));
      final encrypted = enc.Encrypted(raw.sublist(_ivLength));
      return Uint8List.fromList(crypto.decryptBytes(encrypted, iv: iv));
    } catch (_) {
      // Fichier corrompu, clé perdue ou mauvais format : on l'ignore plutôt
      // que de faire planter tout l'écran du coffre.
      return null;
    }
  }

  Future<bool> contains(String deviationId) async {
    final dir = await _dir();
    if (dir == null) return false;
    return _file(dir, deviationId, 'meta').existsSync() &&
        _file(dir, deviationId, 'image').existsSync();
  }

  Future<bool> save(Deviation deviation, Uint8List bytes) async {
    final crypto = await _crypto();
    final dir = await _dir();
    if (crypto == null || dir == null || bytes.isEmpty) return false;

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
        crypto,
        bytes,
      );
      await _writeEncrypted(
        _file(dir, deviation.id, 'meta'),
        crypto,
        utf8.encode(jsonEncode(item.toJson())),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<VaultItem>> list() async {
    final crypto = await _crypto();
    final dir = await _dir();
    if (crypto == null || dir == null) return const [];

    final items = <VaultItem>[];
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File || !entity.path.endsWith('.meta')) continue;
        final name = entity.uri.pathSegments.last;
        final id = name.substring(0, name.length - '.meta'.length);
        if (!_file(dir, id, 'image').existsSync()) continue;
        final raw = await _readEncrypted(entity, crypto);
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
    final crypto = await _crypto();
    final dir = await _dir();
    if (crypto == null || dir == null) return null;
    return _readEncrypted(_file(dir, deviationId, 'image'), crypto);
  }

  Future<void> remove(String deviationId) async {
    final dir = await _dir();
    if (dir == null) return;
    for (final extension in const ['image', 'meta']) {
      final file = _file(dir, deviationId, extension);
      try {
        if (file.existsSync()) await file.delete();
      } on FileSystemException {
        // Fichier déjà supprimé : rien à faire.
      }
    }
  }

  Future<void> clear() async {
    final dir = await _dir();
    if (dir == null) return;
    try {
      for (final entity in dir.listSync()) {
        if (entity is File) entity.deleteSync();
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
      for (final entity in dir.listSync()) {
        if (entity is! File || !entity.path.endsWith('.image')) continue;
        total += entity.lengthSync();
      }
    } on FileSystemException {
      // Fichier disparu : on garde le total déjà calculé.
    }
    return total;
  }
}
