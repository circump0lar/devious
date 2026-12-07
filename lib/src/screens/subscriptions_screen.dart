import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import 'profile_screen.dart';

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key, this.username});

  final String? username;

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  List<UserSummary> _users = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final scope = AppScope.of(context);
    final username = widget.username ?? scope.auth.user?.username;
    if (username == null) {
      setState(() {
        _loading = false;
        _error = context.t('state.empty');
      });
      return;
    }

    try {
      final token = await scope.auth.accessToken();
      final users = await scope.api.friends(username, token: token, limit: 48);
      if (!mounted) return;
      setState(() {
        _users = users;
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

  Future<void> _unwatch(UserSummary user) async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await scope.auth.accessToken();
      await scope.api.unwatch(user.username, token: token);
      if (!mounted) return;
      setState(() {
        _users = _users
            .where((entry) => entry.username != user.username)
            .toList(growable: false);
      });
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: _load,
                child: Text(context.t('action.retry')),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _users.isEmpty ? 1 : _users.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (_users.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(32),
              child: Center(child: Text(context.t('subs.empty'))),
            );
          }
          final user = _users[index];
          return ListTile(
            leading: CircleAvatar(
              backgroundImage: user.userIcon.isEmpty
                  ? null
                  : NetworkImage(user.userIcon),
              child: user.userIcon.isEmpty ? const Icon(Icons.person) : null,
            ),
            title: Text(user.username),
            subtitle: user.tagline == null ? null : Text(user.tagline!),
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
            trailing: TextButton(
              onPressed: () => _unwatch(user),
              child: Text(context.t('subs.unwatch')),
            ),
          );
        },
      ),
    );
  }
}
