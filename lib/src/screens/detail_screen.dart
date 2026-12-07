import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../format.dart';
import '../media.dart';
import '../models.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.deviationId});

  final String deviationId;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Deviation? _deviation;
  String? _error;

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

  Future<void> _open(String? url) async {
    if (url == null) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deviation = _deviation;

    return Scaffold(
      appBar: AppBar(title: Text(deviation?.title ?? 'Deviation')),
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
                                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                  backgroundImage: deviation.author!.userIcon.isEmpty
                                      ? null
                                      : NetworkImage(deviation.author!.userIcon),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  deviation.author!.username,
                                  style: theme.textTheme.bodyMedium,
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
                              if (deviation.categoryPath != null) deviation.categoryPath!,
                            ].where((part) => part.isNotEmpty).join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _Stat(
                                icon: Icons.favorite_border,
                                label: formatCount(deviation.favourites),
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
                          if (deviation.url != null)
                            FilledButton.icon(
                              onPressed: () => _open(deviation.url),
                              icon: const Icon(Icons.open_in_new),
                              label: const Text('Voir sur DeviantArt'),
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
