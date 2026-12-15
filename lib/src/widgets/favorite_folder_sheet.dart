import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';

/// Ouvre le tiroir des dossiers d'un favori et range la deviation dans le
/// dossier choisi. Renvoie le nom du dossier cible, ou `null` si l'utilisateur
/// a fermé le tiroir ou si le favori y était déjà.
Future<String?> pickFavouriteFolder(
  BuildContext context, {
  required String deviationId,
}) async {
  final scope = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final token = await scope.auth.accessToken();
  final current = await scope.api.favouriteFolders(deviationId, token: token);
  final folders = await scope.api.collectionFolders(null, token: token);
  if (!context.mounted) return null;

  if (folders.isEmpty) {
    messenger.showSnackBar(
      SnackBar(content: Text(context.t('fav.noFolders'))),
    );
    return null;
  }

  final currentIds = current.map((folder) => folder.id).toSet();
  final target = await showModalBottomSheet<FolderSummary>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                context.t('fav.moveTo'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            for (final folder in folders)
              ListTile(
                leading: Icon(
                  currentIds.contains(folder.id)
                      ? Icons.folder_open
                      : Icons.folder_outlined,
                ),
                title: Text(folder.name),
                subtitle: folder.size > 0
                    ? Text(context.t('gallery.workCount', {'n': folder.size}))
                    : null,
                trailing: currentIds.contains(folder.id)
                    ? Icon(Icons.check, color: theme.colorScheme.primary)
                    : null,
                enabled: !currentIds.contains(folder.id),
                onTap: currentIds.contains(folder.id)
                    ? null
                    : () => Navigator.of(context).pop(folder),
              ),
          ],
        ),
      );
    },
  );
  if (target == null || !context.mounted) return null;

  if (current.isNotEmpty) {
    await scope.api.moveFave(
      deviationId,
      token: token,
      sourceFolderId: current.first.id,
      targetFolderId: target.id,
    );
  } else {
    await scope.api.copyFaveToFolder(
      deviationId,
      token: token,
      targetFolderId: target.id,
    );
  }
  return target.name;
}
