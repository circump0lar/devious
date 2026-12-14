import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth.dart';
import '../i18n.dart';

const appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.2.4',
);
const repositoryUrl = 'https://github.com/circump0lar/devious';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(context.t('about.title'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Icon(
              Icons.palette_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              context.t('app.name'),
              style: theme.textTheme.headlineSmall,
            ),
          ),
          Center(
            child: Text(
              context.t('about.version', {'version': appVersion}),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.code),
                  title: Text(context.t('about.source')),
                  subtitle: const Text(repositoryUrl),
                  trailing: const Icon(Icons.open_in_new, size: 16),
                  onTap: () => launchUrl(
                    Uri.parse(repositoryUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: const Text('OAuth'),
                  subtitle: Text(
                    'client ${deviantArtClientId.isEmpty ? '—' : deviantArtClientId}'
                    '\n$deviantArtRedirectUri',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            context.t('about.disclaimer'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
