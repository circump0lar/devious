import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

enum FeedSection {
  home('home', 'feed.home'),
  watched('deviantsyouwatch', 'feed.watched'),
  newest('newest', 'feed.newest'),
  popular('popular', 'feed.popular'),
  daily('dailydeviations', 'feed.daily');

  const FeedSection(this.path, this.labelKey);

  final String path;
  final String labelKey;
}

enum TypeFilter {
  all('filter.all', null),
  image('filter.image', {'image', 'gif', 'flash', 'photography', 'digitalart', 'traditional', 'mixed', 'fractal', '3d'}),
  video('filter.video', {'video', 'film'}),
  text('filter.text', {'literature', 'journal', 'status'});

  const TypeFilter(this.labelKey, this.types);

  final String labelKey;
  final Set<String>? types;

  bool matches(Deviation deviation) {
    final types = this.types;
    if (types == null) return true;
    final type = deviation.type?.toLowerCase();
    if (type == null) {
      if (types.contains('video') && deviation.isVideo) return true;
      // Sans type explicite, on considère comme image (cas le plus courant).
      return types.contains('image') ||
          types.contains('photography') ||
          types.contains('digitalart');
    }
    if (types.contains(type)) return true;
    // Les vidéos peuvent être marquées film/video, ou porter des fichiers
    // vidéo sans type explicite.
    if (types.contains('video') && (type == 'film' || type == 'video' || deviation.isVideo)) {
      return true;
    }
    // Le filtre "images" doit garder les deviations visuelles classiques.
    if (types.contains('image') && !const {'literature', 'journal', 'status', 'video', 'film'}.contains(type)) {
      return true;
    }
    return false;
  }
}

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  FeedSection _section = FeedSection.home;
  TypeFilter _filter = TypeFilter.all;

  Future<DeviationPage> _load(int offset, int limit) async {
    final scope = AppScope.of(context);
    final token = await scope.auth.accessToken();
    final mature = scope.settings.matureContent;

    final type = _filter.types;
    if (type == null) {
      return scope.api.browse(
        _section.path,
        token: token,
        offset: offset,
        limit: limit,
        mature: mature,
      );
    }

    // Filtrage côté client : on enchaîne les pages tant qu'aucune deviation
    // du type demandé n'apparaît.
    var page = await scope.api.browse(
      _section.path,
      token: token,
      offset: offset,
      limit: limit,
      mature: mature,
    );
    final items = page.items.where(_filter.matches).toList();
    var nextOffset = page.nextOffset;
    var hasMore = page.hasMore;
    var attempts = 0;

    while (items.isEmpty && hasMore && attempts < 4) {
      attempts += 1;
      page = await scope.api.browse(
        _section.path,
        token: token,
        offset: nextOffset,
        limit: limit,
        mature: mature,
      );
      items.addAll(page.items.where(_filter.matches));
      nextOffset = page.nextOffset;
      hasMore = page.hasMore;
    }

    return DeviationPage(
      items: items,
      hasMore: hasMore,
      nextOffset: nextOffset,
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: FeedSection.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final section = FeedSection.values[index];
              return ChoiceChip(
                label: Text(context.t(section.labelKey)),
                selected: _section == section,
                onSelected: (_) => setState(() => _section = section),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: TypeFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final filter = TypeFilter.values[index];
              return FilterChip(
                label: Text(context.t(filter.labelKey)),
                selected: _filter == filter,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _filter = filter),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DeviationFeedView(
      key: ValueKey('${_section.name}-${_filter.name}'),
      loader: _load,
      header: _header(),
      showEnd: true,
    );
  }
}
