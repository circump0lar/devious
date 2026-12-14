import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../format.dart';
import '../i18n.dart';
import '../links.dart';
import '../models.dart';
import 'deviantart_web_screen.dart';
import 'favorites_screen.dart';
import 'gallery_categories_screen.dart';
import 'gallery_screen.dart';
import 'subscriptions_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.username});

  /// `null` → le compte connecté.
  final String? username;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProfileSummary? _profile;
  bool _loading = true;
  String? _error;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String? get _username =>
      widget.username ?? AppScope.of(context).auth.user?.username;

  bool get _isSelf => _username == AppScope.of(context).auth.user?.username;

  Future<void> _load() async {
    final username = _username;
    if (username == null) {
      setState(() {
        _loading = false;
        _error = context.t('profile.empty');
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final profile = await scope.api.profile(username, token: token);
      if (!mounted) return;
      setState(() {
        _profile = profile;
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

  Future<void> _toggleWatch() async {
    final profile = _profile;
    if (profile == null || _working) return;

    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      final token = await scope.auth.accessToken();
      if (profile.isWatching) {
        await scope.api.unwatch(profile.username, token: token);
      } else {
        await scope.api.watch(profile.username, token: token);
      }
      if (!mounted) return;
      await _load();
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _openWebsite(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return;
    final deviantUri = deviantArtUri(url);
    if (deviantUri != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DeviantArtWebScreen(url: deviantUri),
        ),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final profile = _profile;
    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? context.t('profile.empty'), textAlign: TextAlign.center),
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

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: scheme.surfaceContainerHighest,
                backgroundImage: profile.userIcon.isEmpty
                    ? null
                    : NetworkImage(profile.userIcon),
                child: profile.userIcon.isEmpty ? const Icon(Icons.person, size: 30) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.username, style: theme.textTheme.titleLarge),
                    if (profile.realName != null)
                      Text(
                        profile.realName!,
                        style: theme.textTheme.bodyMedium,
                      ),
                    if (profile.tagline != null)
                      Text(
                        profile.tagline!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              InkWell(
                onTap: () => _open(SubscriptionsScreen(username: profile.username)),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Column(
                    children: [
                      Text(
                        formatCount(profile.friends),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        context.t('profile.friends'),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Column(
                  children: [
                    Text(
                      formatCount(profile.watchers),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      context.t('profile.watchers'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!_isSelf)
            FilledButton.tonalIcon(
              onPressed: _working ? null : _toggleWatch,
              icon: Icon(
                profile.isWatching ? Icons.person_remove_outlined : Icons.person_add_alt,
              ),
              label: Text(
                profile.isWatching
                    ? context.t('subs.unwatch')
                    : context.t('subs.watch'),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _open(GalleryScreen(username: profile.username)),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(context.t('profile.gallery')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _open(
                    Scaffold(
                      appBar: AppBar(
                        title: Text(
                          '${profile.username} · ${context.t('profile.faves')}',
                        ),
                      ),
                      body: FavoritesScreen(username: profile.username),
                    ),
                  ),
                  icon: const Icon(Icons.favorite_border),
                  label: Text(context.t('profile.faves')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _open(
              GalleryCategoriesScreen(username: profile.username),
            ),
            icon: const Icon(Icons.folder_copy_outlined),
            label: Text(context.t('profile.categories')),
          ),
          if (profile.bio != null) ...[
            const SizedBox(height: 20),
            Text(context.t('profile.about'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(profile.bio!, style: theme.textTheme.bodyMedium),
          ],
          if (profile.location != null || profile.website != null || profile.joined != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  if (profile.location != null)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.place_outlined, size: 20),
                      title: Text(profile.location!),
                    ),
                  if (profile.joined != null)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.cake_outlined, size: 20),
                      title: Text(
                        context.t('profile.joined', {
                          'date': formatPublishedTime(profile.joined),
                        }),
                      ),
                    ),
                  if (profile.website != null)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.link, size: 20),
                      title: Text(profile.website!, maxLines: 1),
                      trailing: const Icon(Icons.open_in_new, size: 16),
                      onTap: () => _openWebsite(profile.website),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
