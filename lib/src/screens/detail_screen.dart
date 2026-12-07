import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../app_scope.dart';
import '../format.dart';
import '../media.dart';
import '../models.dart';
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
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<void> _fave() async {
    final deviation = _deviation;
    if (deviation == null || _faving) return;

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _faving = true);

    try {
      final token = await scope.auth.accessToken();
      final total = await scope.api.fave(deviation.id, token: token);
      if (!mounted) return;
      setState(() {
        _faved = true;
        _favourites = total;
      });
      messenger.showSnackBar(
        SnackBar(content: Text('Ajouté aux favoris · ${formatCount(total)}')),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _faving = false);
    }
  }

  Future<void> _download(Deviation deviation) async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _downloading = true);

    try {
      final token = await scope.auth.accessToken();
      final src = await scope.api.downloadSource(deviation.id, token: token);
      if (src == null) {
        throw ApiException("L'artiste n'autorise pas le téléchargement.");
      }

      final response = await http.get(Uri.parse(src));
      if (response.statusCode != 200) {
        throw ApiException('Échec du téléchargement (${response.statusCode}).');
      }

      final cleaned = deviation.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
      await Gal.putImageBytes(
        response.bodyBytes,
        name: cleaned.isEmpty ? 'devious' : cleaned,
        album: 'Devious',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Image enregistrée dans la galerie')),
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

  Future<void> _open(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openGallery(DeviationAuthor author) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GalleryScreen(username: author.username),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deviation = _deviation;

    return Scaffold(
      appBar: AppBar(
        title: Text(deviation?.title ?? 'Deviation'),
        actions: [
          if (deviation != null)
            IconButton(
              onPressed: _faving || _faved ? null : _fave,
              tooltip: _faved ? 'Déjà en favoris' : 'Ajouter aux favoris',
              icon: _faving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_faved ? Icons.favorite : Icons.favorite_border),
            ),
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
              : ListView(
                  children: [
                    _image(deviation, theme),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(deviation.title, style: theme.textTheme.titleLarge),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (deviation.author != null) ...[
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                  backgroundImage: deviation.author!.userIcon.isEmpty
                                      ? null
                                      : NetworkImage(deviation.author!.userIcon),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: InkWell(
                                    onTap: () => _openGallery(deviation.author!),
                                    child: Text(
                                      deviation.author!.username,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              if (deviation.isMature)
                                Chip(
                                  label: const Text('Mature'),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            [
                              formatPublishedTime(deviation.publishedTime),
                              if (deviation.categoryPath != null)
                                deviation.categoryPath!,
                            ].where((part) => part.isNotEmpty).join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _Stat(
                                icon: _faved ? Icons.favorite : Icons.favorite_border,
                                label: formatCount(
                                  _favourites ?? deviation.favourites,
                                ),
                              ),
                              const SizedBox(width: 18),
                              _Stat(
                                icon: Icons.mode_comment_outlined,
                                label: formatCount(deviation.comments),
                              ),
                              if (deviation.isDownloadable) ...[
                                const SizedBox(width: 18),
                                const _Stat(
                                  icon: Icons.download_outlined,
                                  label: 'téléchargeable',
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (deviation.url != null)
                                FilledButton.icon(
                                  onPressed: () => _open(deviation.url),
                                  icon: const Icon(Icons.open_in_new),
                                  label: const Text('Voir sur DeviantArt'),
                                ),
                              if (deviation.isDownloadable)
                                FilledButton.tonalIcon(
                                  onPressed: _downloading
                                      ? null
                                      : () => _download(deviation),
                                  icon: _downloading
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.download),
                                  label: const Text('Télécharger'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _image(Deviation deviation, ThemeData theme) {
    final uri = deviationImageUrl(deviation, full: true);
    if (uri == null) {
      return AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainerHighest,
          child: const Center(child: Text('Aperçu indisponible')),
        ),
      );
    }

    final source = deviation.content ?? deviation.preview;
    final ratio = source != null && source.width > 0 && source.height > 0
        ? (source.width / source.height).clamp(0.5, 2.0)
        : 1.0;

    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: AspectRatio(
        aspectRatio: ratio,
        child: Image.network(
          uri,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : const Center(child: CircularProgressIndicator()),
          errorBuilder: (context, error, stack) =>
              const Center(child: Text('Image indisponible')),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
