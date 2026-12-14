import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import 'deviation_grid.dart';

typedef DeviationLoader = Future<DeviationPage> Function(int offset, int limit);

/// Permet de retirer une vignette déjà chargée (retrait d'un favori).
class DeviationFeedController extends ChangeNotifier {
  _DeviationFeedViewState? _state;

  void remove(String deviationId) => _state?.removeItem(deviationId);
}


/// Grille paginée réutilisable : chargement initial, défilement infini,
/// pull-to-refresh avec bandeau « nouveautés », erreurs et état vide.
class DeviationFeedView extends StatefulWidget {
  const DeviationFeedView({
    super.key,
    required this.loader,
    this.header,
    this.emptyText,
    this.showEnd = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.controller,
    this.overlayBuilder,
  });

  final DeviationLoader loader;
  final Widget? header;
  final String? emptyText;
  final bool showEnd;
  final EdgeInsets padding;
  final DeviationFeedController? controller;
  final Widget? Function(Deviation deviation)? overlayBuilder;

  @override
  State<DeviationFeedView> createState() => _DeviationFeedViewState();
}

class _DeviationFeedViewState extends State<DeviationFeedView> {
  static const _pageSize = 24;

  final ScrollController _controller = ScrollController();

  List<Deviation> _items = const [];
  List<Deviation> _pending = const [];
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
    widget.controller?._state = this;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void removeItem(String deviationId) {
    if (!mounted) return;
    final remaining = _items
        .where((deviation) => deviation.id != deviationId)
        .toList(growable: false);
    if (remaining.length == _items.length) return;
    setState(() {
      _items = remaining;
      // La liste serveur décale la suite d'un cran : recaler l'offset évite de
      // sauter la deviation suivante au prochain chargement.
      if (_nextOffset > 0) _nextOffset -= 1;
    });
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 700) {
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
      setState(() => _loadingMore = true);
    }

    try {
      final page = await widget.loader(reset ? 0 : _nextOffset, _pageSize);
      if (!mounted || id != _requestId) return;

      setState(() {
        if (reset && _items.isNotEmpty && page.items.isNotEmpty) {
          final freshIds = page.items.map((item) => item.id).toSet();
          final known = _items.any((item) => freshIds.contains(item.id));
          if (known && page.items.first.id != _items.first.id) {
            _pending = page.items
                .where((item) => !_items.any((seen) => seen.id == item.id))
                .toList(growable: false);
            _loading = false;
            // La page de rafraîchissement est consommée : sans avancer
            // l'offset, le défilement rechargerait les mêmes éléments.
            _nextOffset = page.nextOffset;
            _hasMore = page.hasMore;
            return;
          }
        }

        _items = reset ? page.items : [..._items, ...page.items];
        _pending = const [];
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
        if (!reset) _hasMore = false;
      });
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _showPending() {
    final merged = [..._pending, ..._items];
    setState(() {
      _items = merged;
      _pending = const [];
    });
    if (_controller.hasClients) {
      _controller.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final small = settings.dataSaver;

    final slivers = <Widget>[
      if (widget.header != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: widget.header,
          ),
        ),
      if (_pending.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Center(
              child: FilledButton.tonalIcon(
                onPressed: _showPending,
                icon: const Icon(Icons.arrow_upward, size: 18),
                label: Text(
                  context.t('state.newItems', {'n': _pending.length}),
                ),
              ),
            ),
          ),
        ),
      if (_error != null && _items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Message(
            text: _error!,
            action: FilledButton.tonal(
              onPressed: () => _load(reset: true),
              child: Text(context.t('action.retry')),
            ),
          ),
        )
      else if (_items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _Message(
                  text: widget.emptyText ?? context.t('state.empty'),
                ),
        )
      else
        DeviationGrid(
          items: _items,
          columns: settings.gridColumns,
          cache: settings.offlineCache,
          small: small,
          padding: widget.padding,
          overlayBuilder: widget.overlayBuilder,
        ),
      if (_loadingMore)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        ),
      if (widget.showEnd && !_hasMore && _items.isNotEmpty && !_loadingMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: Text(
                context.t('state.endOfFeed'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ];

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: CustomScrollView(controller: _controller, slivers: slivers),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}
