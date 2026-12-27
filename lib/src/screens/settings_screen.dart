import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../lock.dart';
import '../settings.dart';
import '../widgets/cached_image.dart';
import 'about_screen.dart';
import 'vault_screen.dart';

const _accentChoices = <(String, int)>[
  ('DeviantArt', 0xFF05CC47),
  ('Bleu', 0xFF4285F4),
  ('Violet', 0xFF9C27B0),
  ('Orange', 0xFFFF7043),
  ('Rose', 0xFFEC407A),
];

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings.title'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Section(title: context.t('settings.appearance')),
          SwitchListTile(
            title: Text(context.t('settings.dynamic')),
            value: settings.dynamicColor,
            onChanged: settings.setDynamicColor,
          ),
          if (!settings.dynamicColor) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                context.t('settings.accent'),
                style: theme.textTheme.labelMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 10,
                children: [
                  for (final choice in _accentChoices)
                    InkWell(
                      onTap: () => settings.setSeedColor(choice.$2),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(choice.$2),
                          shape: BoxShape.circle,
                          border: settings.seedColor == choice.$2
                              ? Border.all(
                                  color: theme.colorScheme.onSurface,
                                  width: 3,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              context.t('settings.theme'),
              style: theme.textTheme.labelMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<AppThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: AppThemeMode.system,
                  label: Text(context.t('settings.system')),
                ),
                ButtonSegment(
                  value: AppThemeMode.light,
                  label: Text(context.t('settings.light')),
                ),
                ButtonSegment(
                  value: AppThemeMode.dark,
                  label: Text(context.t('settings.dark')),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) =>
                  settings.setThemeMode(selection.first),
            ),
          ),
          SwitchListTile(
            title: Text(context.t('settings.amoled')),
            subtitle: Text(context.t('settings.amoledHint')),
            value: settings.amoled,
            onChanged: settings.setAmoled,
          ),
          const SizedBox(height: 8),
          _Section(title: context.t('settings.layout')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              context.t('settings.columns'),
              style: theme.textTheme.labelMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
                ButtonSegment(value: 4, label: Text('4')),
              ],
              selected: {settings.gridColumns},
              onSelectionChanged: (selection) =>
                  settings.setGridColumns(selection.first),
            ),
          ),
          const SizedBox(height: 10),
          ListTile(
            title: Text(context.t('settings.language')),
            trailing: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'fr', label: Text('FR')),
                ButtonSegment(value: 'en', label: Text('EN')),
              ],
              selected: {settings.language},
              onSelectionChanged: (selection) =>
                  settings.setLanguage(selection.first),
            ),
          ),
          _Section(title: context.t('settings.content')),
          SwitchListTile(
            title: Text(context.t('settings.mature')),
            value: settings.matureContent,
            onChanged: settings.setMatureContent,
          ),
          SwitchListTile(
            title: Text(context.t('settings.matureWarning')),
            value: settings.matureWarning,
            onChanged: settings.setMatureWarning,
          ),
          _Section(title: context.t('settings.privacy')),
          SwitchListTile(
            title: Text(context.t('settings.privacyMode')),
            subtitle: Text(context.t('settings.privacyHint')),
            value: settings.privacyMode,
            onChanged: settings.setPrivacyMode,
          ),
          SwitchListTile(
            title: Text(context.t('lock.enabled')),
            subtitle: Text(context.t('lock.hint')),
            value: settings.appLock,
            onChanged: (value) async {
              if (value) {
                final pin = await _askPin(context);
                if (pin == null) return;
                await const PinStore().setPin(pin);
                settings.setAppLock(true);
              } else {
                await const PinStore().clear();
                settings.setAppLock(false);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(context.t('settings.vault')),
            subtitle: Text(context.t('settings.vaultHint')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const VaultScreen()),
            ),
          ),
          _Section(title: context.t('settings.data')),
          SwitchListTile(
            title: Text(context.t('settings.dataSaver')),
            subtitle: Text(context.t('settings.dataSaverHint')),
            value: settings.dataSaver,
            onChanged: settings.setDataSaver,
          ),
          SwitchListTile(
            title: Text(context.t('settings.offline')),
            subtitle: Text(context.t('settings.offlineHint')),
            value: settings.offlineCache,
            onChanged: settings.setOfflineCache,
          ),
          const _CacheTile(),
          _Section(title: context.t('settings.navigation')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              context.t('settings.tabsHint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tab in AppSettings.defaultTabs)
                  FilterChip(
                    label: Text(context.t(_tabLabel(tab))),
                    selected: settings.tabs.contains(tab),
                    onSelected: (selected) {
                      final next = selected
                          ? [...settings.tabs, tab]
                          : settings.tabs.where((entry) => entry != tab).toList();
                      if (next.isNotEmpty) settings.setTabs(next);
                    },
                  ),
              ],
            ),
          ),
          _Section(title: context.t('settings.account')),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(context.t('nav.about')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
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
    );
  }

  static String _tabLabel(String tab) {
    switch (tab) {
      case 'favorites':
        return 'nav.favorites';
      case 'subscriptions':
        return 'nav.subscriptions';
      case 'notifications':
        return 'nav.notifications';
      case 'profile':
        return 'nav.profile';
      default:
        return 'nav.feed';
    }
  }
}

/// La taille du cache doit se relire après nettoyage : un FutureBuilder créé
/// à chaque build ne se rafraîchissait jamais.
class _CacheTile extends StatefulWidget {
  const _CacheTile();

  @override
  State<_CacheTile> createState() => _CacheTileState();
}

class _CacheTileState extends State<_CacheTile> {
  Future<int>? _size;

  @override
  void initState() {
    super.initState();
    _size = ImageCacheStore.instance.size();
  }

  void _refresh() {
    setState(() => _size = ImageCacheStore.instance.size());
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.cleaning_services_outlined),
      title: Text(context.t('settings.clearCache')),
      trailing: FutureBuilder<int>(
        future: _size,
        builder: (context, snapshot) {
          final bytes = snapshot.data ?? 0;
          if (bytes <= 0) return const SizedBox.shrink();
          final size = (bytes / 1048576).toStringAsFixed(1);
          return Text(context.t('settings.megabytes', {'size': size}));
        },
      ),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final cleared = context.t('settings.cacheCleared');
        await ImageCacheStore.instance.clear();
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(content: Text(cleared)));
        _refresh();
      },
    );
  }
}

Future<String?> _askPin(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.t('lock.set')),
      content: TextField(
        controller: controller,
        obscureText: true,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: InputDecoration(
          labelText: context.t('lock.pin'),
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('action.cancel')),
        ),
        FilledButton(
          onPressed: () {
            final pin = controller.text.trim();
            if (pin.length < 4) return;
            Navigator.of(context).pop(pin);
          },
          child: Text(context.t('action.confirm')),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
