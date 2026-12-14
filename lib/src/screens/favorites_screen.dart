import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

enum _FavAction { move, remove }

/// Favoris du compte connecté (ou d'un deviant), avec ses dossiers.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.username});

  final String? username;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final DeviationFeedController _feed = DeviationFeedController();
  final Set<String> _busy = {};

  List<FolderSummary> _folders = const [];
  String? _folderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFolders());
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  Future<void> _loadFolders() async {
    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final folders = await scope.api.collectionFolders(
        widget.username,
        token: token,
      );
      if (!mounted) return;
      setState(() => _folders = folders);
    } on Exception {
      // Sans dossiers, l'écran « Tous » reste utilisable.
    }
  }

  Future<DeviationPage> _load(int offset, int limit) async {
    final scope = AppScope.of(context);
    final token = await scope.auth.accessToken();
    final mature = scope.settings.matureContent;
    final folderId = _folderId;

    if (folderId == null) {
      return scope.api.collection(
        widget.username,
        token: token,
        offset: offset,
        limit: limit,
        mature: mature,
      );
    }
    return scope.api.collectionFolder(
      folderId,
      username: widget.username,
      token: token,
      offset: offset,
      limit: limit,
      mature: mature,
    );
  }

  Future<void> _unfave(Deviation deviation) async {
    if (!_busy.add(deviation.id)) return;
    setState(() {});

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await scope.auth.accessToken();
      await scope.api.unfave(
        deviation.id,
        token: token,
        folderId: _folderId,
      );
      if (!mounted) return;
      _feed.remove(deviation.id);
      messenger.showSnackBar(
        SnackBar(content: Text(context.t('fav.removed'))),
      );
      unawaited(_loadFolders());
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      _busy.remove(deviation.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _move(Deviation deviation) async {
    final sourceId = _folderId;
    if (sourceId == null || _busy.contains(deviation.id)) return;

    final targets = _folders
        .where((folder) => folder.id != sourceId)
        .toList(growable: false);
    final messenger = ScaffoldMessenger.of(context);
    if (targets.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(context.t('fav.noOtherFolder'))),
      );
      return;
    }

    final target = await showModalBottomSheet<FolderSummary>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                context.t('fav.moveTo'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final folder in targets)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                subtitle: folder.size > 0
                    ? Text(context.t('gallery.workCount', {'n': folder.size}))
                    : null,
                onTap: () => Navigator.of(context).pop(folder),
              ),
          ],
        ),
      ),
    );
    if (target == null || !mounted || _busy.contains(deviation.id)) return;

    if (!_busy.add(deviation.id)) return;
    setState(() {});
    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      await scope.api.moveFave(
        deviation.id,
        token: token,
        sourceFolderId: sourceId,
        targetFolderId: target.id,
      );
      if (!mounted) return;
      _feed.remove(deviation.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(context.t('fav.moved', {'folder': target.name})),
        ),
      );
      unawaited(_loadFolders());
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      _busy.remove(deviation.id);
      if (mounted) setState(() {});
    }
  }

  Widget _header() {
    if (_folders.isEmpty) return const SizedBox.shrink();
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
              context.t('fav.folders'),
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
              final selected = folder?.id == _folderId;
              return ChoiceChip(
                label: Text(
                  folder == null
                      ? context.t('fav.all')
                      : (folder.size > 0
                          ? '${folder.name} · ${folder.size}'
                          : folder.name),
                ),
                selected: selected,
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
    final isOwn = widget.username == null ||
        widget.username == AppScope.of(context).auth.user?.username;
    final scheme = Theme.of(context).colorScheme;

    return DeviationFeedView(
      key: ValueKey('fav-${widget.username ?? 'me'}-${_folderId ?? 'all'}'),
      loader: _load,
      header: _header(),
      controller: _feed,
      emptyText: context.t('fav.empty'),
      overlayBuilder: isOwn
          ? (deviation) {
              final busy = _busy.contains(deviation.id);
              return Material(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: PopupMenuButton<_FavAction>(
                  enabled: !busy,
                  tooltip: context.t('fav.manage'),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.more_horiz, size: 20),
                  onSelected: (action) {
                    switch (action) {
                      case _FavAction.move:
                        unawaited(_move(deviation));
                        break;
                      case _FavAction.remove:
                        unawaited(_unfave(deviation));
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    if (_folderId != null)
                      PopupMenuItem(
                        value: _FavAction.move,
                        child: _MenuRow(
                          icon: Icons.drive_file_move_outlined,
                          label: context.t('fav.moveTo'),
                        ),
                      ),
                    PopupMenuItem(
                      value: _FavAction.remove,
                      child: _MenuRow(
                        icon: Icons.heart_broken_outlined,
                        label: context.t('detail.unfave'),
                      ),
                    ),
                  ],
                ),
              );
            }
          : null,
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Flexible(child: Text(label)),
      ],
    );
  }
}
