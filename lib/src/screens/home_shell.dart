import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import 'about_screen.dart';
import 'favorites_screen.dart';
import 'feed_screen.dart';
import 'gallery_screen.dart';
import 'notifications_screen.dart';
import 'deviation_search_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'subscriptions_screen.dart';
import 'tag_screen.dart';
import 'user_search_screen.dart';
import 'vault_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String _tab = 'feed';

  static const _tabIcons = <String, (IconData, IconData)>{
    'feed': (Icons.home_outlined, Icons.home),
    'favorites': (Icons.favorite_border, Icons.favorite),
    'subscriptions': (Icons.people_outline, Icons.people),
    'notifications': (Icons.notifications_none, Icons.notifications),
    'profile': (Icons.person_outline, Icons.person),
  };

  static const _tabLabels = <String, String>{
    'feed': 'nav.feed',
    'favorites': 'nav.favorites',
    'subscriptions': 'nav.subscriptions',
    'notifications': 'nav.notifications',
    'profile': 'nav.profile',
  };

  Widget _tabBody(String tab) {
    switch (tab) {
      case 'favorites':
        return const FavoritesScreen();
      case 'subscriptions':
        return const SubscriptionsScreen();
      case 'notifications':
        return const NotificationsScreen();
      case 'profile':
        return const ProfileScreen();
      default:
        return const FeedScreen();
    }
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _selectTab(String tab) {
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final tabs = scope.settings.tabs;
    final active = tabs.contains(_tab) ? _tab : tabs.first;
    if (active != _tab) _tab = active;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(_tabLabels[active] ?? 'app.name')),
        actions: [
          IconButton(
            tooltip: context.t('nav.settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _push(const SettingsScreen()),
          ),
        ],
      ),
      drawer: _AppDrawer(
        current: active,
        onTab: (tab) {
          Navigator.of(context).pop();
          _selectTab(tab);
        },
        onPush: (screen) {
          Navigator.of(context).pop();
          _push(screen);
        },
      ),
      body: IndexedStack(
        index: tabs.indexOf(active),
        children: [
          // Une clé par onglet : changer l'ordre des onglets ne fait pas
          // passer l'état d'un écran à un autre.
          for (final tab in tabs)
            KeyedSubtree(key: ValueKey(tab), child: _tabBody(tab)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tabs.indexOf(active),
        onDestinationSelected: (index) => _selectTab(tabs[index]),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(
              icon: Icon(_tabIcons[tab]!.$1),
              selectedIcon: Icon(_tabIcons[tab]!.$2),
              label: context.t(_tabLabels[tab]!),
            ),
        ],
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.current,
    required this.onTab,
    required this.onPush,
  });

  final String current;
  final ValueChanged<String> onTab;
  final ValueChanged<Widget> onPush;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final user = scope.auth.user;
    final theme = Theme.of(context);

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    backgroundImage: (user?.userIcon.isNotEmpty ?? false)
                        ? NetworkImage(user!.userIcon)
                        : null,
                    child: (user?.userIcon.isEmpty ?? true)
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.username ?? context.t('app.name'),
                          style: theme.textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'deviantart.com',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            for (final entry in const [
              ('feed', Icons.home_outlined, 'nav.feed'),
              ('favorites', Icons.favorite_border, 'nav.favorites'),
              ('subscriptions', Icons.people_outline, 'nav.subscriptions'),
              ('notifications', Icons.notifications_none, 'nav.notifications'),
              ('profile', Icons.person_outline, 'nav.profile'),
            ])
              ListTile(
                selected: current == entry.$1,
                leading: Icon(entry.$2),
                title: Text(context.t(entry.$3)),
                onTap: () => onTab(entry.$1),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.tag),
              title: Text(context.t('nav.tags')),
              onTap: () => onPush(const TagScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.person_search_outlined),
              title: Text(context.t('nav.search')),
              onTap: () => onPush(const UserSearchScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.image_search_outlined),
              title: Text(context.t('search.artTitle')),
              onTap: () => onPush(const DeviationSearchScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(context.t('nav.vault')),
              onTap: () => onPush(const VaultScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(context.t('nav.gallery')),
              onTap: () {
                final username = scope.auth.user?.username;
                onPush(GalleryScreen(username: username));
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(context.t('nav.settings')),
              onTap: () => onPush(const SettingsScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(context.t('nav.about')),
              onTap: () => onPush(const AboutScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(context.t('action.logout')),
              onTap: () {
                Navigator.of(context).pop();
                scope.auth.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}
