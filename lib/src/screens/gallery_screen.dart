import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models.dart';
import '../widgets/deviation_grid.dart';

/// Galerie d'un deviant (`/gallery/all`).
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, this.username});

  /// `null` → la galerie du compte connecté.
  final String? username;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  static const _pageSize = 24;

  final ScrollController _controller = ScrollController();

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
      final page = await scope.api.gallery(
        widget.username,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.username == null ? 'Ma galerie' : widget.username!),
      ),
      body: DeviationGrid(
        items: _items,
        controller: _controller,
        onRefresh: () => _load(reset: true),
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
                : const Text('Galerie vide.', textAlign: TextAlign.center),
      ),
    );
  }
}
