import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

/// Galerie d'un deviant (`/gallery/all`) avec ses dossiers.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, this.username, this.initialFolderId});

  /// `null` → la galerie du compte connecté.
  final String? username;

  /// Catégorie ouverte directement depuis le profil.
  final String? initialFolderId;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  List<FolderSummary> _folders = const [];
  String? _foldersError;
  String? _folderId;

  @override
  void initState() {
    super.initState();
    _folderId = widget.initialFolderId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFolders());
  }

  Future<void> _loadFolders() async {
    final scope = AppScope.of(context);
    if (mounted) setState(() => _foldersError = null);
    try {
      final token = await scope.auth.accessToken();
      final folders = await scope.api.galleryFolders(widget.username, token: token);
      if (!mounted) return;
      setState(() => _folders = folders);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _foldersError = error.toString());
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
    if (_folders.isEmpty) {
      if (_foldersError == null) return null;
      return Row(
        children: [
          const Icon(Icons.folder_off_outlined, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.t('gallery.categoriesUnavailable'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: _loadFolders,
            child: Text(context.t('action.retry')),
          ),
        ],
      );
    }
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.folder_outlined,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              context.t('gallery.categories'),
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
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
                      : (folder.size > 0
                          ? '${folder.name} · ${folder.size}'
                          : folder.name),
                ),
                selected: folder?.id == _folderId,
                onSelected: (_) => setState(() => _folderId = folder?.id),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.username == null
              ? context.t('nav.gallery')
              : '${widget.username} · ${context.t('gallery.title')}',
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
