import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

/// Recherche de deviations par mot-clé.
class DeviationSearchScreen extends StatefulWidget {
  const DeviationSearchScreen({super.key});

  @override
  State<DeviationSearchScreen> createState() => _DeviationSearchScreenState();
}

class _DeviationSearchScreenState extends State<DeviationSearchScreen> {
  final TextEditingController _input = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<DeviationPage> _load(int offset, int limit) async {
    final scope = AppScope.of(context);
    final token = await scope.auth.accessToken();
    final mature = scope.settings.matureContent;
    if (_query.trim().isEmpty) {
      return const DeviationPage(items: [], hasMore: false, nextOffset: 0);
    }
    return scope.api.searchDeviations(
      _query.trim(),
      token: token,
      offset: offset,
      limit: limit,
      mature: mature,
    );
  }

  void _submit() {
    setState(() => _query = _input.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('search.artTitle'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: context.t('search.artHint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _submit,
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: DeviationFeedView(
              key: ValueKey('search-$_query'),
              loader: _load,
              emptyText: context.t('search.artEmpty'),
            ),
          ),
        ],
      ),
    );
  }
}