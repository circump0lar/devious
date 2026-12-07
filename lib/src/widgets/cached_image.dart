import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Cache d'images disque, volontairement minimal : un fichier par URL dans le
/// répertoire temporaire de l'app, sans index ni base de données.
class ImageCacheStore {
  ImageCacheStore._();

  static final ImageCacheStore instance = ImageCacheStore._();

  Directory? _directory;
  final Map<String, Future<File?>> _pending = {};

  Future<Directory?> _dir() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/devious-images');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return _directory = dir;
    } on Exception {
      return null;
    }
  }

  File? _file(Directory? dir, String url) {
    if (dir == null) return null;
    final name = sha1.convert(utf8.encode(url)).toString();
    return File('${dir.path}/$name');
  }

  Future<File?> get(String url, {bool download = true}) {
    final running = _pending[url];
    if (running != null) return running;
    final future = _load(url, download: download);
    _pending[url] = future;
    future.whenComplete(() => _pending.remove(url));
    return future;
  }

  Future<File?> _load(String url, {required bool download}) async {
    if (url.isEmpty) return null;
    final file = _file(await _dir(), url);
    if (file == null) return null;
    if (file.existsSync() && file.lengthSync() > 0) return file;
    if (!download) return null;

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) return null;
      await file.writeAsBytes(response.bodyBytes, flush: true);
      return file;
    } on Exception {
      return null;
    }
  }

  Future<int> size() async {
    final dir = await _dir();
    if (dir == null || !dir.existsSync()) return 0;
    var total = 0;
    for (final entity in dir.listSync()) {
      if (entity is File) {
        try {
          total += entity.lengthSync();
        } on FileSystemException {
          // Fichier disparu entre-temps : on ignore.
        }
      }
    }
    return total;
  }

  Future<void> clear() async {
    _pending.clear();
    final dir = await _dir();
    if (dir == null || !dir.existsSync()) return;
    for (final entity in dir.listSync()) {
      try {
        entity.deleteSync(recursive: true);
      } on FileSystemException {
        // Rien d'utile à faire.
      }
    }
  }
}

/// Affiche une image distante, en passant par le cache disque quand il est
/// activé. Hors ligne, une image déjà vue reste disponible.
class CachedImage extends StatelessWidget {
  const CachedImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cache = true,
    this.small = false,
  });

  final String? url;
  final BoxFit fit;
  final bool cache;

  /// Réserve une vignette légère (économiseur de données).
  final bool small;

  @override
  Widget build(BuildContext context) {
    final source = url;
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );

    if (source == null || source.isEmpty) {
      return ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: scheme.onSurfaceVariant,
          size: 20,
        ),
      );
    }

    if (!cache) {
      return Image.network(
        source,
        fit: fit,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : placeholder,
        errorBuilder: (context, error, stack) => _broken(scheme),
      );
    }

    return FutureBuilder<File?>(
      future: ImageCacheStore.instance.get(source),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file != null) {
          return Image.file(
            file,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (context, error, stack) => _broken(scheme),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return placeholder;
        }
        return Image.network(
          source,
          fit: fit,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : placeholder,
          errorBuilder: (context, error, stack) => _broken(scheme),
        );
      },
    );
  }

  Widget _broken(ColorScheme scheme) => ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Icon(
          Icons.broken_image_outlined,
          color: scheme.onSurfaceVariant,
          size: 20,
        ),
      );
}
