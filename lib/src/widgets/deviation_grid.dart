import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../screens/detail_screen.dart';
import 'deviation_tile.dart';

class DeviationGrid extends StatelessWidget {
  const DeviationGrid({
    super.key,
    required this.items,
    this.controller,
    this.onRefresh,
    this.header,
    this.empty,
    this.footer,
  });

  final List<Deviation> items;
  final ScrollController? controller;
  final Future<void> Function()? onRefresh;
  final Widget? header;
  final Widget? empty;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final slivers = <Widget>[
      if (header != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: header,
          ),
        ),
      if (items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: empty),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final deviation = items[index];
                return DeviationTile(
                  deviation: deviation,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DetailScreen(deviationId: deviation.id),
                      ),
                    );
                  },
                );
              },
              childCount: items.length,
            ),
          ),
        ),
      if (footer != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Center(child: footer),
          ),
        ),
    ];

    final scrollView = CustomScrollView(controller: controller, slivers: slivers);

    if (onRefresh == null) return scrollView;
    return RefreshIndicator(onRefresh: onRefresh!, child: scrollView);
  }
}
