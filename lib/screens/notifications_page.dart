import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/notification_inbox.dart';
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
    final screen = item.screen;
    // Appeal answers have no screen of their own; they are read in place.
    if (screen != null && item.kind != 'appeal') {
      Navigator.of(context).pop();
      widget.onOpen(screen);
    }
  }

  Future<void> _appeal(InboxItem item) async {
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Appeal this decision'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(hintText: 'Why should this be restored?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Send appeal')),
        ],
      ),
    );
    if (message == null || !mounted) return;
    String? problem;
    try {
      final res = await widget.api.request('POST', '/api/v1/appeals/', body: {
        'target_type': item.data['target_type'],
        'target_id': '${item.data['target_id']}',
        'message': message,
      });
      if (res.statusCode == 201) {
        item.data = {...item.data, 'can_appeal': false};
      } else {
        try {
          problem = '${(jsonDecode(res.body) as Map)['detail']}';
        } catch (_) {
          problem = 'Could not send the appeal.';
        }
      }
    } catch (e) {
      problem = looksOffline(e) ? offlineMessage('Appeals') : 'Could not send the appeal.';
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(problem ?? 'Appeal sent. You will get the answer here.')));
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
                                trailing: item.data['can_appeal'] == true
                                    ? TextButton(
                                        onPressed: () => _appeal(item),
                                        child: const Text('Appeal'))
                                    : null,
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
