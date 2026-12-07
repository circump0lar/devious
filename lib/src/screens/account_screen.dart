import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../auth.dart';
import '../format.dart';
import 'gallery_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: scope.auth,
      builder: (context, _) {
        final user = scope.auth.user;
        if (user == null) {
          return const Center(child: Text('Connecte-toi depuis l’onglet Flux.'));
        }

        final expiry = scope.auth.expiresAt;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  backgroundImage:
                      user.userIcon.isEmpty ? null : NetworkImage(user.userIcon),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.username, style: theme.textTheme.titleLarge),
                      Text(
                        'id ${user.userId}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Session', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Text(
                      expiry == null
                          ? 'Jeton sans expiration connue'
                          : 'Jeton valable jusqu’à ${formatClock(expiry.toLocal())}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Ma galerie'),
                subtitle: const Text('Voir mes deviations publiées'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GalleryScreen(username: user.username),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Application OAuth', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Text(
                      'Client id : ${scope.auth.isConfigured ? deviantArtClientId : 'non défini'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      'Redirect URI : $deviantArtRedirectUri',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      'Scopes : basic, browse, user',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: () => scope.auth.signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
          ],
        );
      },
    );
  }
}
