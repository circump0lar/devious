import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../vault.dart';

/// Coffre local chiffré : les images ne passent jamais par la galerie du
/// téléphone et restent lisibles hors-ligne.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  late Future<List<VaultItem>> _items;

  @override
  void initState() {
    super.initState();
    _items = VaultStore.instance.list();
  }

  void _reload() {
    setState(() {
      _items = VaultStore.instance.list();
    });
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('action.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _remove(VaultItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    final removed = context.t('vault.removed');
    await VaultStore.instance.remove(item.deviationId);
    if (!mounted) return;
    _reload();
    messenger.showSnackBar(SnackBar(content: Text(removed)));
  }

  Future<void> _clear() async {
    final confirmed = await _confirm(
      context.t('vault.clear'),
      context.t('vault.clearConfirm'),
      context.t('action.delete'),
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final cleared = context.t('vault.cleared');
    await VaultStore.instance.clear();
    if (!mounted) return;
    _reload();
    messenger.showSnackBar(SnackBar(content: Text(cleared)));
  }

  Future<void> _open(VaultItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _VaultViewer(item: item)),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('vault.title')),
        actions: [
          IconButton(
            tooltip: context.t('vault.clear'),
            onPressed: _clear,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: FutureBuilder<List<VaultItem>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = snapshot.data ?? const <VaultItem>[];
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 52,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.t('vault.empty'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.t('vault.hint'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.t('vault.hint'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _VaultTile(
                      key: ValueKey(item.deviationId),
                      item: item,
                      onOpen: () => _open(item),
                      onDelete: () => _remove(item),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _VaultTile extends StatefulWidget {
  const _VaultTile({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onDelete,
  });

  final VaultItem item;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  State<_VaultTile> createState() => _VaultTileState();
}

class _VaultTileState extends State<_VaultTile> {
  late Future<Uint8List?> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = VaultStore.instance.imageBytes(widget.item.deviationId);
  }

  @override
  void didUpdateWidget(covariant _VaultTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.deviationId != widget.item.deviationId) {
      _bytes = VaultStore.instance.imageBytes(widget.item.deviationId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Une vignette n'a jamais besoin de décoder l'original en pleine
    // résolution : c'est ce qui faisait exploser la mémoire du coffre.
    final cacheWidth = (MediaQuery.sizeOf(context).width /
            2 *
            MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(240, 720)
        .toInt();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FutureBuilder<Uint8List?>(
                    future: _bytes,
                    builder: (context, snapshot) {
                      final data = snapshot.data;
                      if (data == null) {
                        return ColoredBox(
                          color: scheme.surfaceContainerHighest,
                          child: Center(
                            child: snapshot.connectionState ==
                                    ConnectionState.waiting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    Icons.lock_outline,
                                    color: scheme.onSurfaceVariant,
                                  ),
                          ),
                        );
                      }
                      return Image.memory(
                        data,
                        fit: BoxFit.cover,
                        cacheWidth: cacheWidth,
                        filterQuality: FilterQuality.low,
                        gaplessPlayback: true,
                        errorBuilder: (context, error, stack) => ColoredBox(
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: IconButton.filledTonal(
                      tooltip: context.t('action.delete'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title.isEmpty ? '—' : item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.author.isEmpty ? item.deviationId : item.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaultViewer extends StatefulWidget {
  const _VaultViewer({required this.item});

  final VaultItem item;

  @override
  State<_VaultViewer> createState() => _VaultViewerState();
}

class _VaultViewerState extends State<_VaultViewer> {
  late final Future<Uint8List?> _bytes =
      VaultStore.instance.imageBytes(widget.item.deviationId);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.item.title.isEmpty ? '—' : widget.item.title),
        actions: [
          IconButton(
            tooltip: context.t('action.delete'),
            onPressed: () async {
              final navigator = Navigator.of(context);
              await VaultStore.instance.remove(widget.item.deviationId);
              navigator.pop();
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: FutureBuilder<Uint8List?>(
        future: _bytes,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (data == null) {
            return Center(
              child: Text(
                context.t('state.empty'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
              ),
            );
          }
          final cacheWidth = (MediaQuery.sizeOf(context).width *
                  MediaQuery.devicePixelRatioOf(context))
              .round()
              .clamp(720, 2048)
              .toInt();
          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 5,
            child: Center(
              child: Image.memory(
                data,
                fit: BoxFit.contain,
                cacheWidth: cacheWidth,
                errorBuilder: (context, error, stack) => Text(
                  context.t('state.empty'),
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
