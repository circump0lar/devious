import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

/// Galerie d'un deviant (`/gallery/all`) avec ses dossiers.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, this.username});

  /// `null` → la galerie du compte connecté.
  final String? username;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  List<FolderSummary> _folders = const [];
  String? _folderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFolders());
  }

  Future<void> _loadFolders() async {
    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final folders = await scope.api.galleryFolders(widget.username, token: token);
      if (!mounted) return;
      setState(() => _folders = folders);
    } on Exception {
      // Sans dossiers, la vue « Tout » suffit.
    }
  }

  Future<DeviationPage> _load(int offset, int limit) async {
    final scope = AppScope.of(context);
    final token = await scope.auth.accessToken();
    final mature = scope.settings.matureContent;
    final folderId = _folderId;

    if (folderId == null) {
      return scope.api.gallery(
        widget.username,
        token: token,
        offset: offset,
        limit: limit,
        mature: mature,
      );
    }
    return scope.api.galleryFolder(
      folderId,
      username: widget.username,
      token: token,
      offset: offset,
      limit: limit,
      mature: mature,
    );
  }

  Widget? _header() {
    if (_folders.isEmpty) return null;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _folders.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final folder = index == 0 ? null : _folders[index - 1];
          return ChoiceChip(
            label: Text(
              folder == null
                  ? context.t('gallery.all')
                  : (folder.size > 0 ? '${folder.name} · ${folder.size}' : folder.name),
            ),
            selected: folder?.id == _folderId,
            onSelected: (_) => setState(() => _folderId = folder?.id),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.username == null
              ? context.t('nav.gallery')
              : widget.username!,
        ),
      ),
      body: DeviationFeedView(
        key: ValueKey('gallery-${widget.username ?? 'me'}-${_folderId ?? 'all'}'),
        loader: _load,
        header: _header(),
        emptyText: context.t('gallery.empty'),
      ),
    );
  }
}
