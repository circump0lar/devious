
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../app_scope.dart';
import '../description.dart';
import '../format.dart';
import '../i18n.dart';
import '../links.dart';
import '../media.dart';
import '../models.dart';
import '../vault.dart';
import '../widgets/cached_image.dart';
import '../widgets/description_view.dart';
import '../widgets/video_view.dart';
import 'deviantart_web_screen.dart';
import 'favorites_screen.dart';
import 'gallery_screen.dart';
import 'oauth_screen.dart';
import 'profile_screen.dart';
import 'tag_screen.dart';
import 'vault_screen.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.deviationId,
    this.queue = const [],
    this.initialIndex = 0,
  });

  final String deviationId;

  /// Posts voisins, dans l'ordre du flux d'origine : permet de passer de
  /// l'un à l'autre sans revenir à l'écran d'accueil.
  final List<String> queue;

  /// Position de [deviationId] dans [queue].
  final int initialIndex;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Deviation? _deviation;
  String? _error;
  bool _faving = false;
  bool _moving = false;
  bool _faved = false;
  bool _downloading = false;
  int? _favourites;
  bool _revealed = false;
  bool _inVault = false;
  bool _vaultBusy = false;
  int _page = 0;
  List<Deviation>? _stack;
  final PageController _pageController = PageController();

  late int _index;
  late String _currentId;
  int _loadId = 0;

  List<CommentSummary> _comments = const [];
  bool _commentsLoading = true;
  List<Deviation> _similar = const [];
  Description? _description;
  int _lockedMedia = 0;

  @override
  void initState() {
    super.initState();
    final queue = widget.queue;
    var index = queue.isEmpty ? 0 : widget.initialIndex;
    if (index < 0) index = 0;
    if (queue.isNotEmpty && index >= queue.length) index = queue.length - 1;
    _index = index;
    _currentId = queue.isEmpty ? widget.deviationId : queue[_index];
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_loadId;
    final deviationId = _currentId;
    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final deviation = await scope.api.deviation(deviationId, token: token);
      if (!mounted || requestId != _loadId) return;
      setState(() {
        _deviation = deviation;
        _error = null;
        _faved = deviation.isFavourited;
        _favourites = deviation.favourites;
        _stack = null;
        _page = 0;
        _description = null;
        _lockedMedia = 0;
      });
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      unawaited(_refreshVault(deviation));
      unawaited(_loadExtras(deviation));
      await Future.wait([
        _loadComments(deviationId, token),
        _loadSimilar(deviationId, token),
      ]);
    } on Exception catch (error) {
      if (!mounted || requestId != _loadId) return;
      setState(() => _error = error.toString());
    }
  }

  /// Post précédent / suivant dans la file du flux.
  void _go(int delta) {
    final queue = widget.queue;
    final next = _index + delta;
    if (queue.isEmpty || next < 0 || next >= queue.length) return;

    setState(() {
      _index = next;
      _currentId = queue[next];
      _deviation = null;
      _error = null;
      _comments = const [];
      _commentsLoading = true;
      _similar = const [];
      _faved = false;
      _favourites = null;
      _moving = false;
      _revealed = false;
      _inVault = false;
      _stack = null;
      _page = 0;
      _description = null;
      _lockedMedia = 0;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    unawaited(_load());
  }

  Future<void> _loadComments(String deviationId, String token) async {
    final scope = AppScope.of(context);
    try {
      final comments = await scope.api.comments(deviationId, token: token);
      if (!mounted || _deviation?.id != deviationId) return;
      setState(() {
        _comments = comments;
        _commentsLoading = false;
      });
    } on Exception {
      if (!mounted || _deviation?.id != deviationId) return;
      setState(() => _commentsLoading = false);
    }
  }

  Future<void> _loadSimilar(String deviationId, String token) async {
    final scope = AppScope.of(context);
    try {
      final similar = await scope.api.moreLikeThis(deviationId, token: token);
      if (!mounted || _deviation?.id != deviationId) return;
      setState(() => _similar = similar);
    } on Exception {
      // Les suggestions sont optionnelles.
    }
  }

  Future<void> _toggleFave() async {
    final deviation = _deviation;
    if (deviation == null || _faving || _moving) return;

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    String? folderId;
    if (!_faved) {
      final folder = await _pickFolder();
      if (folder == _folderPickerCancelled) return;
      folderId = folder == _folderPickerNone ? null : folder;
    }

    setState(() => _faving = true);
    try {
      final token = await scope.auth.accessToken();
      if (_faved) {
        await scope.api.unfave(deviation.id, token: token);
        if (!mounted) return;
        setState(() {
          _faved = false;
          _favourites = (_favourites ?? deviation.favourites) - 1;
        });
        messenger.showSnackBar(SnackBar(content: Text(context.t('fav.removed'))));
      } else {
        final total = await scope.api.fave(
          deviation.id,
          token: token,
          folderId: folderId,
        );
        if (!mounted) return;
        setState(() {
          _faved = true;
          _favourites = total;
        });
        messenger.showSnackBar(SnackBar(content: Text(context.t('fav.added'))));
      }
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _faving = false);
    }
  }

  static const _folderPickerCancelled = '__cancel__';
  static const _folderPickerNone = '__none__';

  /// Renvoie l'id du dossier choisi, `_folderPickerNone` pour « aucun
  /// dossier », ou `_folderPickerCancelled` si l'utilisateur ferme la feuille
  /// (fermeture qui ne doit jamais ajouter le favori).
  Future<String?> _pickFolder() async {
    final scope = AppScope.of(context);
    List<FolderSummary> folders = const [];
    try {
      final token = await scope.auth.accessToken();
      folders = await scope.api.collectionFolders(null, token: token);
    } on Exception {
      return null;
    }
    if (folders.isEmpty || !mounted) return null;

    final result = await showModalBottomSheet<Object?>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                context.t('detail.folder'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: Text(context.t('fav.noFolder')),
              onTap: () => Navigator.of(context).pop<String>(_folderPickerNone),
            ),
            for (final folder in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                subtitle: folder.size > 0
                    ? Text(context.t('gallery.workCount', {'n': folder.size}))
                    : null,
                onTap: () => Navigator.of(context).pop<String>(folder.id),
              ),
          ],
        ),
      ),
    );

    if (result is! String) return _folderPickerCancelled;
    return result;
  }

  /// Déplace le favori vers un autre dossier. Le dossier d'origine est lu via
  /// `/deviation/metadata` (`ext_collection`).
  Future<void> _moveFave() async {
    final deviation = _deviation;
    if (deviation == null || _faving || _moving) return;

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _moving = true);
    try {
      final token = await scope.auth.accessToken();
      final current = await scope.api.favouriteFolders(
        deviation.id,
        token: token,
      );
      if (!mounted) return;
      if (current.isEmpty) {
        messenger.showSnackBar(
          SnackBar(content: Text(context.t('fav.noFolder'))),
        );
        return;
      }

      final all = await scope.api.collectionFolders(null, token: token);
      if (!mounted) return;
      final currentIds = current.map((folder) => folder.id).toSet();
      final targets = all
          .where((folder) => !currentIds.contains(folder.id))
          .toList(growable: false);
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
                      ? Text(
                          context.t('gallery.workCount', {'n': folder.size}),
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(folder),
                ),
            ],
          ),
        ),
      );
      if (target == null || !mounted) return;

      await scope.api.moveFave(
        deviation.id,
        token: token,
        sourceFolderId: current.first.id,
        targetFolderId: target.id,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(context.t('fav.moved', {'folder': target.name})),
        ),
      );
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  Future<void> _download(Deviation deviation, {required bool original}) async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final noDownload = context.t('detail.noDownload');
    setState(() => _downloading = true);

    try {
      final token = await scope.auth.accessToken();
      final String? src;
      if (original) {
        src = await scope.api.downloadSource(deviation.id, token: token);
      } else {
        src = deviationImageUrl(deviation, full: true);
      }
      if (src == null) {
        throw ApiException(noDownload);
      }

      final response = await http.get(Uri.parse(src));
      if (response.statusCode != 200) {
        throw ApiException('Échec du téléchargement (${response.statusCode}).');
      }

      final cleaned =
          deviation.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
      await Gal.putImageBytes(
        response.bodyBytes,
        name: cleaned.isEmpty ? 'devious' : cleaned,
        album: 'Devious',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(context.t('detail.saved'))),
      );
    } on GalException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Enregistrement refusé (${error.type.name})')),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _chooseDownload(Deviation deviation) async {
    if (!deviation.isDownloadable) {
      await _download(deviation, original: false);
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.high_quality_outlined),
              title: Text(context.t('detail.downloadOriginal')),
              onTap: () {
                Navigator.of(context).pop();
                _download(deviation, original: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.web_asset_outlined),
              title: Text(context.t('detail.downloadWeb')),
              onTap: () {
                Navigator.of(context).pop();
                _download(deviation, original: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyLink(Deviation deviation) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = context.t('action.copied');
    final url = deviation.url ?? 'https://www.deviantart.com/deviation/${deviation.id}';
    await Clipboard.setData(ClipboardData(text: url));
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// La page publique porte les fichiers supplémentaires et la description.
  /// On la saute en économiseur de données (elle pèse ~1 Mo).
  Future<void> _loadExtras(Deviation deviation) async {
    final scope = AppScope.of(context);
    if (scope.settings.dataSaver) return;
    try {
      final data = await scope.api.pageData(deviation);
      if (!mounted || _deviation?.id != deviation.id) return;
      setState(() {
        if (deviation.stack.length <= 1 && data.stack.isNotEmpty) {
          _stack = [deviation, ...data.stack];
          _page = 0;
        }
        _description = data.description.isEmpty ? null : data.description;
        _lockedMedia = data.lockedCount;
      });
    } on Exception {
      // Une page illisible ne doit pas gêner l'affichage de l'image principale.
    }
  }

  /// Rejoue la connexion pour renouveler les cookies de session web : ce sont
  /// eux qui débloquent les fichiers supplémentaires réservés aux connectés.
  Future<void> _reconnect(Deviation deviation) async {
    final scope = AppScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final request = scope.auth.beginSignIn();
      final success = await navigator.push<bool>(
        MaterialPageRoute<bool>(builder: (_) => OAuthScreen(request: request)),
      );
      if (success != true || !mounted) return;
      setState(() {
        _stack = null;
        _description = null;
      });
      await _loadExtras(deviation);
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  /// Dernier recours quand la session web n'a pas suffi : proposer de la
  /// renouveler au lieu de renvoyer l'utilisateur sur le site.
  Widget _lockedMediaNotice(Deviation deviation) {
    if (_lockedMedia < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.lock_outline),
          title: Text(context.t('detail.lockedMedia', {'n': _lockedMedia})),
          subtitle: Text(context.t('detail.lockedMediaHint')),
          trailing: TextButton(
            onPressed: () => _reconnect(deviation),
            child: Text(context.t('detail.reconnect')),
          ),
        ),
      ),
    );
  }

  Widget _descriptionSection(Deviation deviation, ThemeData theme) {
    final description = _description;
    if (description == null || description.isEmpty) {
      return const SizedBox.shrink();
    }

    final settings = AppScope.of(context).settings;
    final obscure = settings.matureWarning &&
        !_revealed &&
        (deviation.isMature || description.hasMatureImages);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('detail.description'),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          DescriptionView(
            description: description,
            obscure: obscure,
            cache: settings.offlineCache,
            onOpenUrl: _openLink,
            onOpenImage: _openFullscreen,
            onReveal: () => setState(() => _revealed = true),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshVault(Deviation deviation) async {
    final present = await VaultStore.instance.contains(deviation.id);
    if (!mounted || _deviation?.id != deviation.id) return;
    if (present != _inVault) setState(() => _inVault = present);
  }

  /// Garde l'image plein format, chiffrée, dans l'espace privé de l'app.
  Future<void> _toggleVault(Deviation deviation) async {
    if (_vaultBusy) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final unsupported = context.t('vault.unsupported');
    final failed = context.t('vault.error');
    final added = context.t('vault.added');
    final removed = context.t('vault.removed');
    final view = context.t('vault.view');

    if (deviation.isVideo) {
      messenger.showSnackBar(SnackBar(content: Text(unsupported)));
      return;
    }

    setState(() => _vaultBusy = true);
    try {
      if (_inVault) {
        await VaultStore.instance.remove(deviation.id);
        if (!mounted) return;
        setState(() => _inVault = false);
        messenger.showSnackBar(SnackBar(content: Text(removed)));
        return;
      }

      final url = deviationImageUrl(deviation, full: true);
      if (url == null) throw ApiException(failed);
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw ApiException('Échec du téléchargement (${response.statusCode}).');
      }
      final saved = await VaultStore.instance.save(
        deviation,
        response.bodyBytes,
      );
      if (!saved) throw ApiException(failed);
      if (!mounted) return;
      setState(() => _inVault = true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(added),
          action: SnackBarAction(
            label: view,
            onPressed: () => navigator.push(
              MaterialPageRoute<void>(builder: (_) => const VaultScreen()),
            ),
          ),
        ),
      );
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _vaultBusy = false);
    }
  }

  /// Ouvre les liens DeviantArt dans les écrans natifs. Les autres sites
  /// continuent d'utiliser le navigateur.
  Future<void> _openLink(String? url) async {
    final link = parseDeviantArtLink(url);
    if (link == null) {
      await _openExternal(url);
      return;
    }

    switch (link) {
      case DeviationLink():
        final uuid = link.uuid;
        if (uuid != null) {
          _openDetail(uuid);
          return;
        }
        final scope = AppScope.of(context);
        final messenger = ScaffoldMessenger.of(context);
        try {
          final resolved = await scope.api.resolveDeviationUuid(link.url);
          if (!mounted) return;
          if (resolved == null) {
            await _openExternal(link.url);
            return;
          }
          _openDetail(resolved);
        } on Exception catch (error) {
          if (!mounted) return;
          messenger.showSnackBar(SnackBar(content: Text(error.toString())));
        }
      case ProfileLink():
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text(link.username)),
              body: ProfileScreen(username: link.username),
            ),
          ),
        );
      case GalleryLink():
        _openGallery(link.username);
      case FavoritesLink():
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(
                title: Text('${link.username} · ${context.t('fav.title')}'),
              ),
              body: FavoritesScreen(username: link.username),
            ),
          ),
        );
      case TagLink():
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TagScreen(initialTag: link.tag),
          ),
        );
    }
  }

  Future<void> _openExternal(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return;
    final deviantUri = deviantArtUri(url);
    if (deviantUri != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DeviantArtWebScreen(url: deviantUri),
        ),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openGallery(String username) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GalleryScreen(username: username),
      ),
    );
  }

  void _openDetail(String id) {
    final all = _similar.map((item) => item.id).toList(growable: false);
    final index = all.indexOf(id);
    // Un lien externe n'appartient pas forcément à la file « similaires » :
    // lui passer cette file ferait ouvrir une autre deviation.
    final queue = index < 0 ? const <String>[] : all;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          deviationId: id,
          queue: queue,
          initialIndex: index < 0 ? 0 : index,
        ),
      ),
    );
  }

  void _openFullscreen(String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: Center(
              child: CachedImage(url: url, fit: BoxFit.contain, cache: false),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final deviation = _deviation;

    return Scaffold(
      appBar: AppBar(
        title: Text(deviation?.title ?? context.t('app.name')),
        actions: [
          if (widget.queue.length > 1) ...[
            IconButton(
              tooltip: context.t('detail.previous'),
              onPressed: _index > 0 ? () => _go(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: context.t('detail.next'),
              onPressed: _index < widget.queue.length - 1 ? () => _go(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
          if (deviation != null) ...[
            IconButton(
              tooltip: context.t('detail.share'),
              onPressed: () => _copyLink(deviation),
              icon: const Icon(Icons.link),
            ),
            if (_faved)
              IconButton(
                tooltip: context.t('fav.moveTo'),
                onPressed: _faving || _moving ? null : _moveFave,
                icon: _moving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.drive_file_move_outlined),
              ),
            IconButton(
              tooltip: _faved ? context.t('detail.unfave') : context.t('detail.fave'),
              onPressed: _faving || _moving ? null : _toggleFave,
              icon: _faving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_faved ? Icons.favorite : Icons.favorite_border),
            ),
          ],
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          : deviation == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    children: [
                      _swipeableMedia(deviation, scheme),
                      _lockedMediaNotice(deviation),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(deviation.title, style: theme.textTheme.titleLarge),
                            const SizedBox(height: 10),
                            _authorRow(deviation, theme, scheme),
                            const SizedBox(height: 8),
                            Text(
                              [
                                if (deviation.publishedTime != null)
                                  context.t('detail.published', {
                                    'date': formatPublishedTime(deviation.publishedTime),
                                  }),
                                if (deviation.categoryPath != null)
                                  deviation.categoryPath!,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _statsRow(deviation, scheme),
                            const SizedBox(height: 16),
                            _actions(deviation),
                          ],
                        ),
                      ),
                      _descriptionSection(deviation, theme),
                      if (_similar.isNotEmpty) _similarSection(theme),
                      _commentsSection(theme, scheme),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  /// Balayage horizontal : post précédent / suivant. Désactivé quand la
  /// publication est elle-même une pile, pour laisser le PageView interne
  /// gérer le passage d'une image à l'autre.
  Widget _swipeableMedia(Deviation deviation, ColorScheme scheme) {
    final media = _mediaSection(deviation, scheme);
    final stackLength = (_stack ?? deviation.stack).length;
    if (widget.queue.length < 2 || stackLength > 1) return media;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) {
          _go(1);
        } else if (velocity > 250) {
          _go(-1);
        }
      },
      child: media,
    );
  }

  /// Une deviation peut regrouper plusieurs images/vidéos : on les affiche
  /// en piles swipeables, avec un compteur et des points de position.
  Widget _mediaSection(Deviation deviation, ColorScheme scheme) {
    final items = _stack ??
        (deviation.isStack ? deviation.stack : <Deviation>[deviation]);

    if (items.length == 1) {
      return _mediaItem(items.first, scheme);
    }

    final ratio = deviationAspectRatio(items[_page.clamp(0, items.length - 1)]);
    return AspectRatio(
      aspectRatio: ratio.clamp(0.6, 1.8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: items.length,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) => _mediaItem(
              items[index],
              scheme,
              fill: true,
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text(
                  context.t('detail.stackCount', {
                    'index': _page + 1,
                    'total': items.length,
                  }),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
          if (items.length <= 8)
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var index = 0; index < items.length; index++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            width: index == _page ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: index == _page
                                  ? Colors.white
                                  : Colors.white54,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mediaItem(Deviation item, ColorScheme scheme, {bool fill = false}) {
    final settings = AppScope.of(context).settings;
    final obscure = item.isMature && settings.matureWarning && !_revealed;

    if (item.isVideo && !obscure) {
      return DeviationVideoPlayer(
        // Une clé par fichier : changer de post recrée le lecteur au lieu de
        // garder la vidéo (et sa position) du post précédent.
        key: ValueKey('video-${item.id}'),
        deviation: item,
        dataSaver: settings.dataSaver,
      );
    }

    return _image(item, scheme, obscure, fill: fill);
  }

  Widget _image(
    Deviation deviation,
    ColorScheme scheme,
    bool obscure, {
    bool fill = false,
  }) {
    final uri = deviationImageUrl(deviation, full: true);

    final Widget content;
    if (uri == null) {
      content = Center(child: Text(context.t('state.empty')));
    } else if (obscure) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.visibility_off_outlined,
                color: scheme.onSurface,
                size: 40,
              ),
              const SizedBox(height: 10),
              Text(
                context.t('detail.matureBody'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => setState(() => _revealed = true),
                child: Text(context.t('detail.show')),
              ),
            ],
          ),
        ),
      );
    } else {
      // Le zoom et le déplacement vivent dans la vue plein écran : garder un
      // InteractiveViewer ici captait le balayage horizontal, empêchant de
      // passer au post suivant.
      content = GestureDetector(
        onTap: () => _openFullscreen(uri),
        child: Hero(
          tag: 'deviation-${deviation.id}',
          child: CachedImage(
            url: uri,
            fit: BoxFit.contain,
            cache: AppScope.of(context).settings.offlineCache,
          ),
        ),
      );
    }

    final source = deviation.content ?? deviation.preview;
    final ratio = source != null && source.width > 0 && source.height > 0
        ? (source.width / source.height).clamp(0.5, 2.0)
        : 1.0;

    final box = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: content,
    );

    if (fill) return box;
    return AspectRatio(aspectRatio: ratio, child: box);
  }

  Widget _authorRow(Deviation deviation, ThemeData theme, ColorScheme scheme) {
    final author = deviation.author;
    if (author == null) return const SizedBox.shrink();

    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: scheme.surfaceContainerHighest,
          backgroundImage:
              author.userIcon.isEmpty ? null : NetworkImage(author.userIcon),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: InkWell(
            onTap: () => _openGallery(author.username),
            child: Text(
              author.username,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.primary),
            ),
          ),
        ),
        const Spacer(),
        if (deviation.isMature)
          Chip(
            label: Text(context.t('detail.mature')),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }

  Widget _statsRow(Deviation deviation, ColorScheme scheme) {
    return Row(
      children: [
        _Stat(
          icon: _faved ? Icons.favorite : Icons.favorite_border,
          label: formatCount(_favourites ?? deviation.favourites),
          scheme: scheme,
        ),
        const SizedBox(width: 18),
        _Stat(
          icon: Icons.mode_comment_outlined,
          label: formatCount(deviation.comments),
          scheme: scheme,
        ),
        if (deviation.views > 0) ...[
          const SizedBox(width: 18),
          _Stat(
            icon: Icons.visibility_outlined,
            label: formatCount(deviation.views),
            scheme: scheme,
          ),
        ],
        if (deviation.isDownloadable) ...[
          const SizedBox(width: 18),
          _Stat(
            icon: Icons.download_outlined,
            label: context.t('detail.downloadable'),
            scheme: scheme,
          ),
        ],
      ],
    );
  }

  Widget _actions(Deviation deviation) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (!deviation.isVideo)
          FilledButton.tonalIcon(
            onPressed: _downloading ? null : () => _chooseDownload(deviation),
            icon: _downloading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
            label: Text(context.t('detail.download')),
          ),
        if (!deviation.isVideo)
          OutlinedButton.icon(
            onPressed: _vaultBusy ? null : () => _toggleVault(deviation),
            icon: _vaultBusy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_inVault ? Icons.lock : Icons.lock_outline),
            label: Text(
              _inVault ? context.t('vault.remove') : context.t('vault.add'),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _copyLink(deviation),
          icon: const Icon(Icons.link),
          label: Text(context.t('detail.share')),
        ),
      ],
    );
  }

  Widget _similarSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
          child: Text(
            context.t('detail.similar'),
            style: theme.textTheme.titleSmall,
          ),
        ),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _similar.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = _similar[index];
              final url = deviationImageUrl(item, small: true);
              return SizedBox(
                width: 130,
                child: InkWell(
                  onTap: () => _openDetail(item.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedImage(url: url, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _commentsSection(ThemeData theme, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 16, 8),
          child: Text(
            context.t('detail.comments'),
            style: theme.textTheme.titleSmall,
          ),
        ),
        if (_commentsLoading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (_comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              context.t('detail.noComments'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final comment in _comments) _commentTile(comment, theme, scheme),
      ],
    );
  }

  Widget _commentTile(CommentSummary comment, ThemeData theme, ColorScheme scheme) {
    final author = comment.author;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: scheme.surfaceContainerHighest,
                backgroundImage: (author?.userIcon.isNotEmpty ?? false)
                    ? NetworkImage(author!.userIcon)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                author?.username ?? '—',
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(width: 8),
              Text(
                formatPublishedTime(comment.date),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.body, style: theme.textTheme.bodyMedium),
          for (final reply in comment.replies.take(3))
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 6),
              child: Text(
                '↳ ${reply.author?.username ?? '—'} : ${reply.body}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.scheme});

  final IconData icon;
  final String label;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
