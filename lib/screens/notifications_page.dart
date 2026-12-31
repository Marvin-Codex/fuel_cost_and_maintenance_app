import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/notification_inbox.dart';
import '../widgets/details_sheet.dart';
import '../widgets/offline_notice.dart';

/// The inbox: payment decisions, package expiry, service reminders, community moderation.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.api, required this.onOpen});

  final ApiService api;

  /// Called with the notification's `screen` (billing, maintenance, map) after the page closes.
  final void Function(String screen) onOpen;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _inbox = NotificationInbox.instance;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ok = await _inbox.refresh(widget.api);
    if (mounted) {
      setState(() {
        _loading = false;
        _failed = !ok;
      });
    }
  }

  static IconData _icon(String kind) {
    switch (kind) {
      case 'billing':
        return Icons.receipt_long_outlined;
      case 'plan':
        return Icons.workspace_premium_outlined;
      case 'reminder':
        return Icons.build_circle_outlined;
      case 'appeal':
        return Icons.gavel_outlined;
      case 'moderation':
        return Icons.map_outlined;
      case 'welcome':
        return Icons.waving_hand_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  void _open(InboxItem item) {
    if (!item.read) {
      _inbox.markRead(widget.api, ids: [item.id]);
      setState(() {});
    }
    // Preview first; the linked page is one tap away from the sheet.
    final screen = item.screen;
    showDetailsSheet(
      context,
      title: item.title,
      subtitle: item.createdAt.toLocal().toString().split('.').first,
      rows: [('Message', item.body.isEmpty ? 'No further details.' : item.body)],
      actions: [
        if (screen != null)
          DetailsAction('Open', () {
            Navigator.of(context).pop();
            widget.onOpen(screen);
          }),
        DetailsAction('Delete', () {
          _inbox.remove(widget.api, item);
          setState(() {});
        }, danger: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _inbox.items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (items.any((i) => !i.read))
            TextButton(
              onPressed: () {
                _inbox.markRead(widget.api);
                setState(() {});
              },
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: Column(children: [
        const OfflineBanner('Notifications',
            margin: EdgeInsets.fromLTRB(16, 12, 16, 0)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: items.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 120),
                          Center(
                              child: Text(_failed
                                  ? "Couldn't load notifications. Pull down to retry."
                                  : "You're all caught up."))
                        ])
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final item = items[i];
                            return Dismissible(
                              key: ValueKey(item.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                  color: Colors.red.shade400,
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  child: const Icon(Icons.delete_outline, color: Colors.white)),
                              onDismissed: (_) {
                                _inbox.remove(widget.api, item);
                                setState(() {});
                              },
                              child: ListTile(
                                tileColor: item.read
                                    ? null
                                    : Theme.of(context).colorScheme.primary.withOpacity(0.07),
                                leading: Icon(_icon(item.kind)),
                                title: Text(item.title,
                                    style: TextStyle(
                                        fontWeight: item.read ? FontWeight.w500 : FontWeight.w700)),
                                subtitle: Text(
                                    [if (item.body.isNotEmpty) item.body, _ago(item.createdAt)]
                                        .join('\n')),
                                isThreeLine: item.body.isNotEmpty,
                                onTap: () => _open(item),
                              ),
                            );
                          },
                        ),
                ),
        ),
      ]),
    );
  }
}
