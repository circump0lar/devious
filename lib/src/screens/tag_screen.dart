import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models.dart';
import '../widgets/deviation_grid.dart';

class TagScreen extends StatefulWidget {
  const TagScreen({super.key});

  @override
  State<TagScreen> createState() => _TagScreenState();
}

class _TagScreenState extends State<TagScreen> {
  static const _pageSize = 24;

  final TextEditingController _input = TextEditingController();
  final ScrollController _controller = ScrollController();

  String _tag = '';
  List<Deviation> _items = const [];
  bool _hasMore = true;
  int _nextOffset = 0;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _input.dispose();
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

  Future<void> _search(String raw) async {
    final tag = raw.trim().replaceFirst(RegExp(r'^#'), '');
    if (tag.isEmpty) return;
    setState(() {
      _tag = tag;
      _items = const [];
      _nextOffset = 0;
      _hasMore = true;
    });
    await _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_tag.isEmpty) return;
    if (!reset && (_loadingMore || _loading || !_hasMore)) return;

    final id = ++_requestId;
    setState(() {
      _loading = true;
      if (reset) _error = null;
    });

    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final page = await scope.api.browseTag(
        _tag,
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
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _input,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'digital painting, cosplay, pixelart…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                onPressed: () => _search(_input.text),
              ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (_tag.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '#$_tag · ${_items.length} résultat${_items.length > 1 ? 's' : ''}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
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
              : const Text(
                  'Cherche un tag pour parcourir ses deviations.',
                  textAlign: TextAlign.center,
                ),
    );
  }
}
