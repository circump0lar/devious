import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../app_scope.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';

enum _MessageKind {
  comments('comments', 'notif.comments'),
  replies('replies', 'notif.replies'),
  activity('activity', 'notif.activity');

  const _MessageKind(this.apiType, this.labelKey);

  final String apiType;
  final String labelKey;
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  _MessageKind _kind = _MessageKind.comments;
  List<MessageSummary> _messages = const [];
  bool _loading = true;
  String? _error;
  bool _scopeMissing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _scopeMissing = false;
    });

    final scope = AppScope.of(context);
    try {
      final token = await scope.auth.accessToken();
      final messages = await scope.api.messages(
        _kind.apiType,
        token: token,
        limit: 40,
      );
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _scopeMissing = error.status == 401 || error.status == 403;
        _error = error.toString();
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<_MessageKind>(
            showSelectedIcon: false,
            segments: [
              for (final kind in _MessageKind.values)
                ButtonSegment(value: kind, label: Text(context.t(kind.labelKey))),
            ],
            selected: {_kind},
            onSelectionChanged: (selection) {
              setState(() => _kind = selection.first);
              _load();
            },
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _scopeMissing
                                  ? context.t('notif.needRescope')
                                  : _error!,
                              textAlign: TextAlign.center,
                            ),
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
                      child: ListView.separated(
                        itemCount: _messages.isEmpty ? 1 : _messages.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          if (_messages.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.all(32),
                              child: Center(child: Text(context.t('notif.empty'))),
                            );
                          }
                          final message = _messages[index];
                          final subtitle = message.body ?? message.subject;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  Theme.of(context).colorScheme.surfaceContainerHighest,
                              child: Icon(
                                message.isNew
                                    ? Icons.mark_email_unread_outlined
                                    : Icons.mail_outline,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              message.author ?? message.subject ?? '—',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: subtitle == null
                                ? null
                                : Text(
                                    subtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            trailing: Text(
                              formatPublishedTime(message.date),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
