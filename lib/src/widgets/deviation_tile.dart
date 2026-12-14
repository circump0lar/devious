import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../format.dart';
import '../i18n.dart';
import '../media.dart';
import '../models.dart';
import 'cached_image.dart';

class DeviationTile extends StatelessWidget {
  const DeviationTile({
    super.key,
    required this.deviation,
    required this.onTap,
    this.cache = true,
    this.small = false,
    this.overlay,
  });

  final Deviation deviation;
  final VoidCallback onTap;
  final bool cache;
  final bool small;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = AppScope.of(context).settings;
    final uri = deviationImageUrl(deviation, small: small);
    final obscure = deviation.isMature && settings.matureWarning;

    Widget image = uri == null
        ? ColoredBox(color: scheme.surfaceContainerHighest)
        : CachedImage(url: uri, fit: BoxFit.cover, cache: cache);

    if (obscure) {
      image = Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: image,
          ),
          ColoredBox(color: scheme.surface.withValues(alpha: 0.35)),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.visibility_off_outlined, color: scheme.onSurface),
                const SizedBox(height: 4),
                Text(
                  context.t('detail.mature'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image,
                  if (overlay != null)
                    Positioned(top: 4, right: 4, child: overlay!),
                  if (deviation.stack.length > 1)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: _MediaBadge(
                        icon: Icons.collections_outlined,
                        label: '${deviation.stack.length}',
                      ),
                    ),
                  if (deviation.isVideo)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: _MediaBadge(
                        icon: Icons.play_arrow,
                        label: null,
                      ),
                    ),
                  if (deviation.isMature && !obscure)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.scrim.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            '18+',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: scheme.onInverseSurface,
                                ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    deviation.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          deviation.author?.username ??
                              context.t('state.unknown'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.favorite_border,
                        size: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        formatCount(deviation.favourites),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petit badge « pile d'images » ou « vidéo » sur la vignette.
class _MediaBadge extends StatelessWidget {
  const _MediaBadge({required this.icon, required this.label});

  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: label == null ? 4 : 6,
          vertical: 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 2),
              Text(
                label!,
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
