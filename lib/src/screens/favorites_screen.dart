import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';
import '../widgets/favorite_folder_sheet.dart';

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
      await scope.api.unfave(deviation.id, token: token);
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
    if (!_busy.add(deviation.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    final viewingFolder = _folderId;
    setState(() {});
    try {
      final folder = await pickFavouriteFolder(
        context,
        deviationId: deviation.id,
      );
      if (folder == null || !mounted) return;
      // Dans « Tous », le favori reste affiché (il est juste rangé) ; dans un
      // dossier précis, il en sort puisqu'il a changé de dossier.
      if (viewingFolder != null) _feed.remove(deviation.id);
      messenger.showSnackBar(
        SnackBar(content: Text(context.t('fav.moved', {'folder': folder}))),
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

    return DeviationFeedView(
      key: ValueKey('fav-${widget.username ?? 'me'}-${_folderId ?? 'all'}'),
      loader: _load,
      header: _header(),
      controller: _feed,
      emptyText: context.t('fav.empty'),
      overlayBuilder: isOwn
          ? (deviation) {
              final busy = _busy.contains(deviation.id);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _OverlayButton(
                    tooltip: context.t('detail.unfave'),
                    icon: Icons.star,
                    busy: busy,
                    onPressed:
                        busy ? null : () => unawaited(_unfave(deviation)),
                  ),
                  const SizedBox(width: 4),
                  _OverlayButton(
                    tooltip: context.t('fav.moveTo'),
                    icon: Icons.folder_outlined,
                    onPressed:
                        busy ? null : () => unawaited(_move(deviation)),
                  ),
                ],
              );
            }
          : null,
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.busy = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: 18,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          minimumSize: const Size(34, 34),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: busy
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon),
      ),
    );
  }
}
