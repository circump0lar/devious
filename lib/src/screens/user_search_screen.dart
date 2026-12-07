import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import 'profile_screen.dart';

class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final TextEditingController _input = TextEditingController();

  List<UserSummary> _results = const [];
  bool _loading = false;
  bool _searched = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _input.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
      _searched = true;
    });

    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final results = await scope.api.searchUsers(query, token: token);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('search.title'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: context.t('search.hint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _search,
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : _results.isEmpty
                        ? Center(
                            child: Text(
                              _searched
                                  ? context.t('search.empty')
                                  : context.t('state.empty'),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _results.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final user = _results[index];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundImage: user.userIcon.isEmpty
                                      ? null
                                      : NetworkImage(user.userIcon),
                                  child: user.userIcon.isEmpty
                                      ? const Icon(Icons.person)
                                      : null,
                                ),
                                title: Text(user.username),
                                subtitle: user.tagline == null
                                    ? null
                                    : Text(user.tagline!),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => Scaffold(
                                        appBar: AppBar(title: Text(user.username)),
                                        body: ProfileScreen(username: user.username),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
