import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// One inbox message from the server.
class InboxItem {
  InboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.screen,
    required this.createdAt,
    required this.read,
    this.data = const {},
  });

  final int id;
  final String kind;
  final String title;
  final String body;

  /// Where tapping it should go: billing, maintenance, map (or null).
  final String? screen;

  /// Extra fields from the server (for appealable notices: target_type, target_id, can_appeal).
  Map data;
  final DateTime createdAt;
  bool read;

  static InboxItem? fromJson(Object? j) {
    if (j is! Map || j['id'] is! int) return null;
    final data = j['data'] is Map ? j['data'] as Map : const {};
    return InboxItem(
      id: j['id'] as int,
      kind: '${j['kind'] ?? 'system'}',
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      screen: data['screen']?.toString(),
      createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
      read: j['read'] == true,
      data: data,
    );
  }
}

/// The signed-in person's notifications. [unread] drives the app-bar badge; call [refresh] on
/// sync, on resume and every few minutes. Offline or signed out it just keeps the last answer.
class NotificationInbox {
  NotificationInbox._();
  static final NotificationInbox instance = NotificationInbox._();

  final ValueNotifier<int> unread = ValueNotifier(0);
  List<InboxItem> items = const [];

  void clear() {
    items = const [];
    unread.value = 0;
  }

  /// Fetches the inbox. Returns false when it could not be reached.
  Future<bool> refresh(ApiService api, {int limit = 50}) async {
    try {
      final res = await api.request('GET', '/api/v1/notifications/', query: {'limit': '$limit'});
      if (res.statusCode != 200) return false;
      final body = jsonDecode(res.body) as Map;
      items = [
        for (final e in (body['results'] as List? ?? const []))
          if (InboxItem.fromJson(e) != null) InboxItem.fromJson(e)!
      ];
      unread.value = (body['unread_count'] as int?) ?? 0;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> markRead(ApiService api, {List<int>? ids}) async {
    for (final i in items) {
      if (ids == null || ids.contains(i.id)) i.read = true;
    }
    unread.value = items.where((i) => !i.read).length;
    try {
      await api.request('POST', '/api/v1/notifications/read/',
          body: ids == null ? {'all': true} : {'ids': ids});
    } catch (_) {
      // Offline: it will show as unread again after the next refresh.
    }
  }

  Future<void> remove(ApiService api, InboxItem item) async {
    items = [for (final i in items) if (i.id != item.id) i];
    unread.value = items.where((i) => !i.read).length;
    try {
      await api.request('DELETE', '/api/v1/notifications/${item.id}/');
    } catch (_) {}
  }
}
