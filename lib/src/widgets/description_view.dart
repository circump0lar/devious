import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../description.dart';
import '../i18n.dart';
import '../media.dart';
import '../models.dart';
import 'cached_image.dart';

/// Affiche la description de l'artiste : paragraphes, liens et images
/// intégrées (blocs `da-deviation` de DeviantArt).
class DescriptionView extends StatelessWidget {
  const DescriptionView({
    super.key,
    required this.description,
    required this.obscure,
    required this.onOpenUrl,
    required this.onOpenImage,
    required this.onReveal,
    this.cache = true,
  });

  final Description description;
  final bool obscure;
  final bool cache;
  final ValueChanged<String> onOpenUrl;
  final ValueChanged<String> onOpenImage;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    if (description.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final block in description.blocks)
          switch (block) {
            DescriptionParagraph(:final runs) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Paragraph(runs: runs, onOpenUrl: onOpenUrl),
            ),
            DescriptionImage(:final deviation, :final url) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DescriptionImage(
                deviation: deviation,
                url: url,
                obscure: obscure,
                cache: cache,
                onOpenImage: onOpenImage,
                onReveal: onReveal,
              ),
            ),
          },
      ],
    );
  }
}

class _Paragraph extends StatefulWidget {
  const _Paragraph({required this.runs, required this.onOpenUrl});

  final List<DescriptionRun> runs;
  final ValueChanged<String> onOpenUrl;

  @override
  State<_Paragraph> createState() => _ParagraphState();
}

class _ParagraphState extends State<_Paragraph> {
  final List<TapGestureRecognizer?> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _buildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _Paragraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.runs, oldWidget.runs)) return;
    _disposeRecognizers();
    _buildRecognizers();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _buildRecognizers() {
    _recognizers
      ..clear()
      ..addAll(
        widget.runs.map((run) {
          final href = run.href;
          if (href == null) return null;
          return TapGestureRecognizer()..onTap = () => widget.onOpenUrl(href);
        }),
      );
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer?.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Text.rich(
      TextSpan(
        children: [
          for (var index = 0; index < widget.runs.length; index++)
            TextSpan(
              text: widget.runs[index].text,
              recognizer: _recognizers[index],
              style: widget.runs[index].href == null
                  ? null
                  : TextStyle(
                      color: scheme.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: scheme.primary,
                    ),
            ),
        ],
      ),
      style: theme.textTheme.bodyMedium,
    );
  }
}

class _DescriptionImage extends StatelessWidget {
  const _DescriptionImage({
    required this.deviation,
    required this.url,
    required this.obscure,
    required this.cache,
    required this.onOpenImage,
    required this.onReveal,
  });

  final Deviation? deviation;
  final String? url;
  final bool obscure;
  final bool cache;
  final ValueChanged<String> onOpenImage;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    final item = deviation;
    final source = item != null
        ? deviationImageUrl(item, full: true)
        : (url == null || url!.isEmpty ? null : url);
    if (source == null || source.isEmpty) return const SizedBox.shrink();

    final image = item?.content ?? item?.preview;
    final width = image?.width ?? 0;
    final height = image?.height ?? 0;
    final ratio = width > 0 && height > 0
        ? (width / height).clamp(0.5, 2.0)
        : 1.0;
    final scheme = Theme.of(context).colorScheme;

    if (obscure) {
      return AspectRatio(
        aspectRatio: ratio,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.visibility_off_outlined,
                  color: scheme.onSurfaceVariant,
                  size: 28,
                ),
                const SizedBox(height: 6),
                Text(
                  context.t('detail.mature'),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                TextButton(
                  onPressed: onReveal,
                  child: Text(context.t('detail.show')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => onOpenImage(source),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: ratio,
          child: CachedImage(url: source, fit: BoxFit.contain, cache: cache),
        ),
      ),
    );
  }
}
