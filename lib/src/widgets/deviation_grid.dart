import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../screens/detail_screen.dart';
import 'deviation_tile.dart';

/// Grille de vignettes, en sliver pour s'insérer dans les listes paginées.
class DeviationGrid extends StatelessWidget {
  const DeviationGrid({
    super.key,
    required this.items,
    this.columns = 2,
    this.cache = true,
    this.small = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.overlayBuilder,
  });

  final List<Deviation> items;
  final int columns;
  final bool cache;
  final bool small;
  final EdgeInsets padding;
  final Widget? Function(Deviation deviation)? overlayBuilder;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: padding,
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns.clamp(2, 4),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: columns >= 3 ? 0.62 : 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final deviation = items[index];
            return DeviationTile(
              deviation: deviation,
              cache: cache,
              small: small,
              overlay: overlayBuilder?.call(deviation),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DetailScreen(
                      deviationId: deviation.id,
                      // Le flux déjà chargé sert de file de navigation : on
                      // passe au post suivant sans repasser par la grille.
                      queue: [for (final item in items) item.id],
                      initialIndex: index,
                    ),
                  ),
                );
              },
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }
}
