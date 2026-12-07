import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

/// Favoris du compte connecté (ou d'un deviant), avec ses dossiers.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.username});

  final String? username;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final DeviationFeedController _feed = DeviationFeedController();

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
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Widget _header() {
    if (_folders.isEmpty) return const SizedBox.shrink();
    return SizedBox(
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
                  : (folder.size > 0 ? '${folder.name} · ${folder.size}' : folder.name),
            ),
            selected: selected,
            onSelected: (_) => setState(() => _folderId = folder?.id),
          );
        },
      ),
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
          ? (deviation) => IconButton.filledTonal(
                tooltip: context.t('detail.unfave'),
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: () => _unfave(deviation),
                icon: const Icon(Icons.favorite),
              )
          : null,
    );
  }
}
