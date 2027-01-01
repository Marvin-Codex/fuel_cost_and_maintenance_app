import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Icon-only sync/online indicator for the app bar. The colour and icon follow the mode, a badge
/// counts everything waiting to upload, and tapping opens a small panel with the details.
class SyncStatusButton extends StatelessWidget {
  const SyncStatusButton({
    super.key,
    required this.state,
    required this.pendingRecords,
    required this.pendingUploads,
    required this.lastSynced,
    required this.signedIn,
    required this.onSync,
    this.problems = const [],
  });

  final SyncState state;
  final int pendingRecords;
  final int pendingUploads;
  final DateTime? lastSynced;
  final bool signedIn;
  final VoidCallback onSync;

  /// Why the last sync failed, one line each (empty when it went well).
  final List<String> problems;

  static const _offlineColor = Color(0xFFD64545);
  static const _syncingColor = Color(0xFF2F7DE1);

  Color get _color => switch (state) {
        SyncState.synced => AppColors.ok,
        SyncState.syncing => _syncingColor,
        SyncState.pending => AppColors.warn,
        SyncState.offline => _offlineColor,
        SyncState.problem => _offlineColor,
      };

  IconData get _icon => switch (state) {
        SyncState.synced => Icons.cloud_done_outlined,
        SyncState.syncing => Icons.sync,
        SyncState.pending => Icons.cloud_upload_outlined,
        SyncState.offline => Icons.cloud_off_outlined,
        SyncState.problem => Icons.sync_problem_outlined,
      };

  String get _title => switch (state) {
        SyncState.synced => 'All synced',
        SyncState.syncing => 'Syncing...',
        SyncState.pending => 'Waiting to upload',
        SyncState.offline => 'Offline',
        SyncState.problem => 'Sync problem',
      };

  String get _hint => switch (state) {
        SyncState.synced => 'Everything on this phone is backed up.',
        SyncState.syncing => 'Uploading your changes now.',
        SyncState.pending => 'Changes upload automatically when you are online.',
        SyncState.offline => 'You can keep working. Changes upload when you are back online.',
        SyncState.problem => 'The server refused some changes. They stay on this phone and are retried.',
      };

  String _ago(DateTime? t) {
    if (t == null) return 'Not yet this session';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final total = pendingRecords + pendingUploads;
    final color = _color;
    final canSync = signedIn && state != SyncState.offline && state != SyncState.syncing;
    final icon = state == SyncState.syncing
        ? _Spin(child: Icon(_icon, color: color))
        : Icon(_icon, color: color);
    return Semantics(
      liveRegion: true,
      label: 'Sync status: $_title${total > 0 ? ', $total waiting' : ''}',
      child: PopupMenuButton<String>(
        tooltip: _title,
        icon: Badge(
          isLabelVisible: total > 0,
          label: Text(total > 99 ? '99+' : '$total'),
          backgroundColor: color,
          textColor: Colors.white,
          child: icon,
        ),
        onSelected: (v) {
          if (v == 'sync') onSync();
        },
        itemBuilder: (context) {
          final muted = Theme.of(context).colorScheme.onSurfaceVariant;
          Widget row(IconData i, String label, String value) => Row(children: [
                Icon(i, size: 18, color: muted),
                const SizedBox(width: 10),
                Expanded(child: Text(label)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
              ]);
          return [
            PopupMenuItem<String>(
              enabled: false,
              child: SizedBox(
                width: 240,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(_icon, color: color),
                    const SizedBox(width: 8),
                    Text(_title,
                        style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 15)),
                  ]),
                  const SizedBox(height: 4),
                  Text(_hint, style: TextStyle(fontSize: 12, color: muted)),
                  const Divider(height: 18),
                  row(Icons.edit_note_outlined, 'Records to sync', '$pendingRecords'),
                  const SizedBox(height: 8),
                  row(Icons.photo_library_outlined, 'Pictures and videos', '$pendingUploads'),
                  const SizedBox(height: 8),
                  row(Icons.schedule, 'Last synced', signedIn ? _ago(lastSynced) : 'Sign in to sync'),
                  if (problems.isNotEmpty) ...[
                    const Divider(height: 18),
                    for (final line in problems.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(line, style: TextStyle(fontSize: 12, color: color)),
                      ),
                    if (problems.length > 4)
                      Text('+${problems.length - 4} more', style: TextStyle(fontSize: 12, color: muted)),
                  ],
                ]),
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'sync',
              enabled: canSync,
              child: const ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.sync),
                title: Text('Sync now'),
              ),
            ),
          ];
        },
      ),
    );
  }
}

class _Spin extends StatefulWidget {
  const _Spin({required this.child});
  final Widget child;

  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _c, child: widget.child);
}
