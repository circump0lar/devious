import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import '../widgets/deviation_feed_view.dart';

class TagScreen extends StatefulWidget {
  const TagScreen({super.key, this.initialTag});

  final String? initialTag;

  @override
  State<TagScreen> createState() => _TagScreenState();
}

class _TagScreenState extends State<TagScreen> {
  final TextEditingController _input = TextEditingController();

  String _tag = '';

  @override
  void initState() {
    super.initState();
    final initial = _normalize(widget.initialTag);
    if (initial != null) {
      _tag = initial;
      _input.text = initial;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (initial != null) {
        AppScope.of(context).settings.rememberTag(initial);
        return;
      }
      final history = AppScope.of(context).settings.tagHistory;
      if (history.isEmpty) return;
      setState(() {
        _tag = history.first;
        _input.text = history.first;
      });
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  static String? _normalize(String? raw) {
    final tag = raw?.trim().replaceFirst(RegExp(r'^#'), '').toLowerCase();
    return tag == null || tag.isEmpty ? null : tag;
  }

  void _search(String raw) {
    final tag = _normalize(raw);
    if (tag == null) return;
    AppScope.of(context).settings.rememberTag(tag);
    setState(() {
      _tag = tag;
      _input.text = tag;
    });
  }

  Future<DeviationPage> _load(int offset, int limit) async {
    final scope = AppScope.of(context);
    final token = await scope.auth.accessToken();
    return scope.api.browseTag(
      _tag,
      token: token,
      offset: offset,
      limit: limit,
      mature: scope.settings.matureContent,
    );
  }

  Widget _header() {
    final settings = AppScope.of(context).settings;
    final history = settings.tagHistory;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _input,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: context.t('tag.hint'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_forward),
              onPressed: () => _search(_input.text),
            ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                context.t('tag.history'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: settings.clearTagHistory,
                child: Text(context.t('tag.clear')),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in history)
                InputChip(
                  label: Text(tag),
                  onPressed: () => _search(tag),
                  onDeleted: () => settings.forgetTag(tag),
                ),
            ],
          ),
        ],
        if (_tag.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '#$_tag',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('nav.tags'))),
      body: _tag.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _header(),
                const SizedBox(height: 40),
                Center(
                  child: Text(
                    context.t('tag.empty'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            )
          : DeviationFeedView(
              key: ValueKey(_tag),
              loader: _load,
              header: _header(),
              emptyText: context.t('state.empty'),
            ),
    );
  }
}
