import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models.dart';
import '../widgets/deviation_grid.dart';

enum FeedKind {
  watched('Abonnements', 'deviantsyouwatch'),
  home('Accueil', 'home'),
  newest('Nouveautés', 'newest'),
  popular('Populaires', 'popular');

  const FeedKind(this.label, this.path);

  final String label;
  final String path;
}

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  static const _pageSize = 24;

  final ScrollController _controller = ScrollController();

  FeedKind _kind = FeedKind.watched;
  List<Deviation> _items = const [];
  bool _hasMore = true;
  int _nextOffset = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 600) {
      _load(reset: false);
    }
  }

  Future<void> _load({required bool reset}) async {
    if (!reset && (_loadingMore || _loading || !_hasMore)) return;

    final id = ++_requestId;
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      _loadingMore = true;
    }

    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final page = await scope.api.browse(
        _kind.path,
        token: token,
        offset: reset ? 0 : _nextOffset,
        limit: _pageSize,
      );
      if (!mounted || id != _requestId) return;

      setState(() {
        _items = reset ? page.items : [..._items, ...page.items];
        _nextOffset = page.nextOffset;
        _hasMore = page.hasMore;
        _loading = false;
        _error = null;
      });
    } on Exception catch (error) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    } finally {
      _loadingMore = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DeviationGrid(
      items: _items,
      controller: _controller,
      onRefresh: () => _load(reset: true),
      header: Wrap(
        spacing: 8,
        children: [
          SegmentedButton<FeedKind>(
            segments: [
              for (final kind in FeedKind.values)
                ButtonSegment(value: kind, label: Text(kind.label)),
            ],
            selected: {_kind},
            showSelectedIcon: false,
            onSelectionChanged: (selection) {
              setState(() {
                _kind = selection.first;
                _items = const [];
                _nextOffset = 0;
                _hasMore = true;
              });
              _load(reset: true);
            },
          ),
        ],
      ),
      footer: _loadingMore
          ? const Padding(
              padding: EdgeInsets.only(top: 12),
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : null,
      empty: _loading
          ? const CircularProgressIndicator()
          : _error != null
              ? Text(_error!, textAlign: TextAlign.center)
              : const Text('Rien à afficher ici.'),
    );
  }
}
