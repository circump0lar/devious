
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../app_scope.dart';
import '../format.dart';
import '../i18n.dart';
import '../media.dart';
import '../models.dart';
import '../widgets/cached_image.dart';
import 'gallery_screen.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.deviationId});

  final String deviationId;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Deviation? _deviation;
  String? _error;
  bool _faving = false;
  bool _faved = false;
  bool _downloading = false;
  int? _favourites;
  bool _revealed = false;

  List<CommentSummary> _comments = const [];
  bool _commentsLoading = true;
  List<Deviation> _similar = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final deviation = await scope.api.deviation(widget.deviationId, token: token);
      if (!mounted) return;
      setState(() => _deviation = deviation);
      await Future.wait([_loadComments(token), _loadSimilar(token)]);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<void> _loadComments(String token) async {
    final scope = AppScope.of(context);
    try {
      final comments = await scope.api.comments(widget.deviationId, token: token);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _commentsLoading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() => _commentsLoading = false);
    }
  }

  Future<void> _loadSimilar(String token) async {
    final scope = AppScope.of(context);
    try {
      final similar = await scope.api.moreLikeThis(widget.deviationId, token: token);
      if (!mounted) return;
      setState(() => _similar = similar);
    } on Exception {
      // Les suggestions sont optionnelles.
    }
  }

  Future<void> _toggleFave() async {
    final deviation = _deviation;
    if (deviation == null || _faving) return;

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    String? folderId;
    if (!_faved) {
      folderId = await _pickFolder();
      if (folderId == _folderPickerCancelled) return;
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

  /// Renvoie l'id du dossier choisi, `null` pour « aucun dossier », ou
  /// `_folderPickerCancelled` si l'utilisateur ferme la feuille.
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
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: Text(context.t('detail.folder')),
              onTap: () => Navigator.of(context).pop<String?>(null),
            ),
            for (final folder in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                subtitle: folder.size > 0 ? Text('${folder.size}') : null,
                onTap: () => Navigator.of(context).pop<String>(folder.id),
              ),
          ],
        ),
      ),
    );

    if (result == null) return null;
    return result is String ? result : _folderPickerCancelled;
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

  Future<void> _openExternal(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return;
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DetailScreen(deviationId: id)),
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
    final settings = AppScope.of(context).settings;
    final obscure = deviation != null &&
        deviation.isMature &&
        settings.matureWarning &&
        !_revealed;

    return Scaffold(
      appBar: AppBar(
        title: Text(deviation?.title ?? context.t('app.name')),
        actions: [
          if (deviation != null) ...[
            IconButton(
              tooltip: context.t('detail.share'),
              onPressed: () => _copyLink(deviation),
              icon: const Icon(Icons.link),
            ),
            IconButton(
              tooltip: _faved ? context.t('detail.unfave') : context.t('detail.fave'),
              onPressed: _faving ? null : _toggleFave,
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
                      _image(deviation, scheme, obscure),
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
                      if (_similar.isNotEmpty) _similarSection(theme),
                      _commentsSection(theme, scheme),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _image(Deviation deviation, ColorScheme scheme, bool obscure) {
    final uri = deviationImageUrl(deviation, full: true);
    if (uri == null) {
      return AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(child: Text(context.t('state.empty'))),
        ),
      );
    }

    final source = deviation.content ?? deviation.preview;
    final ratio = source != null && source.width > 0 && source.height > 0
        ? (source.width / source.height).clamp(0.5, 2.0)
        : 1.0;

    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: AspectRatio(
        aspectRatio: ratio,
        child: obscure
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.visibility_off_outlined, color: scheme.onSurface, size: 40),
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
              )
            : GestureDetector(
                onTap: () => _openFullscreen(uri),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Hero(
                    tag: 'deviation-${deviation.id}',
                    child: CachedImage(
                      url: uri,
                      fit: BoxFit.contain,
                      cache: AppScope.of(context).settings.offlineCache,
                    ),
                  ),
                ),
              ),
      ),
    );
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
        OutlinedButton.icon(
          onPressed: () => _copyLink(deviation),
          icon: const Icon(Icons.link),
          label: Text(context.t('detail.share')),
        ),
        if (deviation.url != null)
          OutlinedButton.icon(
            onPressed: () => _openExternal(deviation.url),
            icon: const Icon(Icons.open_in_new),
            label: Text(context.t('action.open')),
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
