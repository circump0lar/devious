import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../i18n.dart';
import '../models.dart';
import 'gallery_screen.dart';

/// Catégories (dossiers) de la galerie d'un deviant.
class GalleryCategoriesScreen extends StatefulWidget {
  const GalleryCategoriesScreen({super.key, required this.username});

  final String username;

  @override
  State<GalleryCategoriesScreen> createState() =>
      _GalleryCategoriesScreenState();
}

class _GalleryCategoriesScreenState extends State<GalleryCategoriesScreen> {
  List<FolderSummary> _folders = const [];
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
    try {
      final token = await scope.auth.accessToken();
      final folders = await scope.api.galleryFolders(
        widget.username,
        token: token,
      );
      if (!mounted) return;
      setState(() {
        _folders = folders;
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

  void _open(String? folderId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GalleryScreen(
          username: widget.username,
          initialFolderId: folderId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.t('gallery.categoriesOf', {'username': widget.username}),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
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
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.apps),
                        title: Text(context.t('gallery.all')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(null),
                      ),
                      if (_folders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                          child: Column(
                            children: [
                              Icon(
                                Icons.folder_off_outlined,
                                size: 42,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                context.t('gallery.noCategories'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final folder in _folders)
                          ListTile(
                            leading: const Icon(Icons.folder_outlined),
                            title: Text(folder.name),
                            subtitle: folder.size > 0
                                ? Text(context.t('gallery.workCount', {
                                    'n': folder.size,
                                  }))
                                : null,
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(folder.id),
                          ),
                    ],
                  ),
                ),
    );
  }
}
