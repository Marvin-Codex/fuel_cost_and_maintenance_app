import 'dart:convert';
import '../../widgets/offline_notice.dart';
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import 'incident_stats_page.dart';
import 'map_api.dart';
import 'map_models.dart';

/// Staff-only queue of places waiting for review.
///
/// Defence in depth: the More menu only lists this screen for moderators, DashboardPage only
/// builds it for them, this widget renders nothing without [isModerator], and the API itself
/// answers 403 to anyone who is not staff. The API is the only check that actually counts.
class MapModerationPage extends StatefulWidget {
  const MapModerationPage({
    super.key,
    required this.api,
    required this.isModerator,
  });

  final ApiService api;
  final bool isModerator;

  @override
  State<MapModerationPage> createState() => _MapModerationPageState();
}

class _MapModerationPageState extends State<MapModerationPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    // Never build any moderation UI (or call its endpoints) for non-moderators.
    if (!widget.isModerator) return const SizedBox.shrink();
    return Column(
      children: [
        const OfflineBanner('Moderation', margin: EdgeInsets.fromLTRB(16, 12, 16, 0)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Wrap(spacing: 8, children: [
              for (final (i, label) in const [
                'Submissions', 'Edits', 'Flags', 'Hidden', 'Appeals', 'Activity', 'Incidents'
              ].indexed)
                ChoiceChip(
                  label: Text(label),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                ),
            ]),
          ),
        ),
        Expanded(
          child: switch (_tab) {
            0 => _SubmissionsQueue(key: const ValueKey('submissions'), api: widget.api),
            1 => _EditsQueue(key: const ValueKey('edits'), api: widget.api),
            2 => _FlagsQueue(key: const ValueKey('flags'), api: widget.api),
            3 => _HiddenQueue(key: const ValueKey('hidden'), api: widget.api),
            4 => _AppealsQueue(key: const ValueKey('appeals'), api: widget.api),
            5 => _ActivityLog(key: const ValueKey('activity'), api: widget.api),
            _ => IncidentStatsPage(key: const ValueKey('incidents'), api: widget.api),
          },
        ),
      ],
    );
  }
}

/// Everything a moderator hid (places, reviews, road reports, pictures and videos), so it can
/// be put back.
class _HiddenQueue extends StatefulWidget {
  const _HiddenQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_HiddenQueue> createState() => _HiddenQueueState();
}

class _HiddenQueueState extends State<_HiddenQueue> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  static const _labels = {'place': 'Place', 'review': 'Review', 'road_report': 'Road report'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _maps(Object? data) =>
      [for (final e in (data is List ? data : const [])) if (e is Map) Map<String, dynamic>.from(e)];

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final content = await widget.api.request('GET', '/api/v1/community-hidden/');
      final pics = await widget.api
          .request('GET', '/api/v1/media/pending/', query: {'status': 'hidden'});
      if (content.statusCode != 200 || pics.statusCode != 200) {
        throw Exception('Could not load hidden content.');
      }
      final items = _maps((jsonDecode(content.body) as Map)['results']);
      for (final p in _maps(jsonDecode(pics.body))) {
        items.add({
          'target_type': 'media',
          'target_id': p['id'],
          'label': 'Hidden ${p['kind'] == 'video' ? 'video' : 'picture'}',
          'detail': '${p['purpose']} · from ${p['owner']}',
          'thumb': p['thumb_url'],
        });
      }
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('Moderation')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _restore(Map<String, dynamic> item) async {
    try {
      final isMedia = item['target_type'] == 'media';
      final res = isMedia
          ? await widget.api.request('POST', '/api/v1/media/${item['target_id']}/review/',
              body: {'action': 'approve'})
          : await widget.api.request('POST', '/api/v1/community-hidden/',
              body: {'target_type': item['target_type'], 'target_id': item['target_id']});
      if (res.statusCode != 200) throw Exception('Could not unhide that.');
      if (mounted) {
        setState(() => _items = [
              for (final i in _items)
                if (i['target_id'] != item['target_id']) i
            ]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(looksOffline(e)
                ? offlineMessage('Moderation')
                : e.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_items.isEmpty) return const Center(child: Text('Nothing is hidden.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final item = _items[i];
          final detail = '${item['detail'] ?? ''}';
          return Card(
            child: ListTile(
              leading: item['thumb'] != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network('${item['thumb']}',
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)))
                  : null,
              title: Text('${item['label']}'),
              subtitle: Text([
                _labels[item['target_type']] ?? '',
                if (detail.isNotEmpty) detail,
                if (item['expired'] == true) 'already expired',
              ].where((s) => s.isNotEmpty).join(' · ')),
              trailing: TextButton(onPressed: () => _restore(item), child: const Text('Unhide')),
            ),
          );
        },
      ),
    );
  }
}

class _FlagsQueue extends StatefulWidget {
  const _FlagsQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_FlagsQueue> createState() => _FlagsQueueState();
}

class _FlagsQueueState extends State<_FlagsQueue> {
  late final MapApi _map = MapApi(widget.api);
  List<ModFlag> _items = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _map.openFlags();
      if (mounted) setState(() => _items = items);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(ModFlag flag, String action) async {
    setState(() {
      _busyId = flag.id;
      _error = null;
    });
    try {
      await _map.resolveFlag(flag.id, action);
      if (!mounted) return;
      // One decision closes every open flag on the same item.
      setState(() => _items = _items
          .where((f) => !(f.targetType == flag.targetType && f.targetId == flag.targetId))
          .toList());
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Flagged content', style: textTheme.headlineSmall),
          const SizedBox(height: 12),
          if (_error != null)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_error!, style: TextStyle(color: scheme.onErrorContainer)),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text('No open flags.',
                    style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            )
          else
            for (final flag in _items)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        flag.targetExists ? flag.targetLabel : 'Content no longer exists',
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        '${flag.targetType.replaceAll('_', ' ')} · ${flag.reasonLabel} · by ${flag.reportedBy}${flag.flagCount > 1 ? ' · ${flag.flagCount} flags' : ''}',
                        style: textTheme.bodySmall,
                      ),
                      if (flag.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('"${flag.note}"'),
                      ],
                      if (flag.targetText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(flag.targetText),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: _busyId == flag.id ? null : () => _decide(flag, 'hide'),
                            style: FilledButton.styleFrom(backgroundColor: scheme.error),
                            child: const Text('Hide content'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _busyId == flag.id ? null : () => _decide(flag, 'dismiss'),
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

const _actionLabels = {
  'place.edit_accept': 'Accepted place edit',
  'place.edit_reject': 'Rejected place edit',
  'place.approve': 'Approved place',
  'place.hide': 'Hid place',
  'review.hide': 'Hid review',
  'road_report.hide': 'Hid road report',
  'road_report.autohide': 'Road report auto-hidden',
  'flag.actioned': 'Closed flags (content hidden)',
  'flag.dismissed': 'Dismissed flags',
};

class _ActivityLog extends StatefulWidget {
  const _ActivityLog({super.key, required this.api});
  final ApiService api;

  @override
  State<_ActivityLog> createState() => _ActivityLogState();
}

class _ActivityLogState extends State<_ActivityLog> {
  late final MapApi _map = MapApi(widget.api);
  List<AuditEntry> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _map.auditLog();
      if (mounted) setState(() => _items = items);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _when(DateTime? value) {
    if (value == null) return '';
    final t = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Moderator activity',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          if (_error != null)
            Text(_error!, style: TextStyle(color: scheme.error)),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty && _error == null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text('No moderator activity yet.',
                    style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            )
          else
            for (final e in _items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_actionLabels[e.action] ?? e.action),
                subtitle: Text('${e.targetLabel} · by ${e.actorName} · ${_when(e.createdAt)}'),
              ),
        ],
      ),
    );
  }
}


const _fieldLabels = {
  'name': 'Name',
  'description': 'Description',
  'address_text': 'Address',
  'phone': 'Phone',
  'whatsapp': 'WhatsApp',
  'email': 'Email',
  'hours': 'Hours',
  'specializations': 'Specialties',
  'latitude': 'Latitude',
  'longitude': 'Longitude',
};

String _show(Object? v) {
  if (v == null || v == '') return '(empty)';
  if (v is List) return v.isEmpty ? '(none)' : v.join(', ');
  return v.toString();
}

class _EditsQueue extends StatefulWidget {
  const _EditsQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_EditsQueue> createState() => _EditsQueueState();
}

class _EditsQueueState extends State<_EditsQueue> {
  late final MapApi _map = MapApi(widget.api);
  List<ModEdit> _items = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _map.pendingEdits();
      if (mounted) setState(() => _items = items);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(ModEdit edit, {required bool accept}) async {
    setState(() {
      _busyId = edit.id;
      _error = null;
    });
    try {
      if (accept) {
        await _map.acceptEdit(edit.id);
      } else {
        await _map.rejectEdit(edit.id);
      }
      if (mounted) setState(() => _items = _items.where((e) => e.id != edit.id).toList());
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Suggested edits', style: textTheme.headlineSmall),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty && _error == null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text('No pending suggestions.',
                    style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            )
          else
            for (final edit in _items)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(edit.placeName, style: textTheme.titleMedium),
                      Text('suggested by ${edit.proposedBy}', style: textTheme.bodySmall),
                      if (edit.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('"${edit.note}"'),
                      ],
                      const SizedBox(height: 8),
                      for (final key in edit.changes.keys)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_fieldLabels[key] ?? key,
                                  style: textTheme.labelLarge),
                              Text(
                                _show(edit.current[key]),
                                style: TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                  color: scheme.error,
                                ),
                              ),
                              Text(
                                _show(edit.changes[key]),
                                style: const TextStyle(color: Color(0xFF15803D)),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: _busyId == edit.id ? null : () => _decide(edit, accept: true),
                            child: const Text('Accept'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _busyId == edit.id ? null : () => _decide(edit, accept: false),
                            style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                            child: const Text('Reject'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}


/// Authors asking for hidden content to be put back. Restoring un-hides it; denying needs a reason.
class _AppealsQueue extends StatefulWidget {
  const _AppealsQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_AppealsQueue> createState() => _AppealsQueueState();
}

class _AppealsQueueState extends State<_AppealsQueue> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.request('GET', '/api/v1/appeals/queue/');
      if (res.statusCode != 200) throw Exception('Could not load appeals.');
      final data = (jsonDecode(res.body) as Map)['results'] as List? ?? const [];
      if (mounted) {
        setState(() {
          _items = [for (final e in data) if (e is Map) Map<String, dynamic>.from(e)];
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('Moderation')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(Map<String, dynamic> appeal, String decision) async {
    final controller = TextEditingController();
    final reply = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(decision == 'restore' ? 'Restore this content?' : 'Deny this appeal?'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(
              hintText: decision == 'restore'
                  ? 'Optional note to the person'
                  : 'Reason for the person (required)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(decision == 'restore' ? 'Restore' : 'Deny')),
        ],
      ),
    );
    if (reply == null) return;
    try {
      final res = await widget.api.request('POST', '/api/v1/appeals/${appeal['id']}/decide/',
          body: {'decision': decision, 'response': reply});
      if (res.statusCode != 200) {
        var detail = 'Could not save the decision.';
        try {
          detail = '${(jsonDecode(res.body) as Map)['detail']}';
        } catch (_) {}
        throw Exception(detail);
      }
      if (mounted) {
        setState(() => _items = [
              for (final i in _items)
                if (i['id'] != appeal['id']) i
            ]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(looksOffline(e)
                ? offlineMessage('Moderation')
                : e.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    return RefreshIndicator(
      onRefresh: _load,
      child: _items.isEmpty
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: Text('No open appeals.')),
            ])
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (_, i) {
                final a = _items[i];
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${a['label']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${a['target_type']}'.replaceAll('_', ' ') + ' · from ${a['user']}',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text('“${a['message']}”'),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    TextButton(
                        onPressed: () => _decide(a, 'deny'), child: const Text('Deny')),
                    FilledButton(
                        onPressed: () => _decide(a, 'restore'), child: const Text('Restore')),
                  ]),
                ]);
              },
            ),
    );
  }
}


/// Places and reports with the pictures/videos that came with them. Decide the place and each
/// file separately; anything rejected needs a reason (pick a template or type one).
class _SubmissionsQueue extends StatefulWidget {
  const _SubmissionsQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_SubmissionsQueue> createState() => _SubmissionsQueueState();
}

class _SubmissionsQueueState extends State<_SubmissionsQueue> {
  List<Map<String, dynamic>> _groups = const [];
  Map<String, List<String>> _templates = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.request('GET', '/api/v1/contributions/submissions/');
      if (res.statusCode != 200) throw Exception('Could not load submissions.');
      final body = jsonDecode(res.body) as Map;
      final templates = <String, List<String>>{};
      (body['templates'] as Map? ?? const {}).forEach((k, v) {
        templates['$k'] = [for (final t in (v as List)) '$t'];
      });
      if (mounted) {
        setState(() {
          _groups = [for (final g in (body['results'] as List)) Map<String, dynamic>.from(g as Map)];
          _templates = templates;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('Moderation')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _groups.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    return RefreshIndicator(
      onRefresh: _load,
      child: _groups.isEmpty
          ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Nothing is waiting.'))])
          : ListView(padding: const EdgeInsets.all(12), children: [
              for (final g in _groups)
                _SubmissionCard(
                  key: ValueKey('${g['target_type']}-${g['target_id']}'),
                  api: widget.api,
                  group: g,
                  templates: _templates,
                  onDone: _load,
                ),
            ]),
    );
  }
}

class _SubmissionCard extends StatefulWidget {
  const _SubmissionCard({
    super.key,
    required this.api,
    required this.group,
    required this.templates,
    required this.onDone,
  });
  final ApiService api;
  final Map<String, dynamic> group;
  final Map<String, List<String>> templates;
  final Future<void> Function() onDone;

  @override
  State<_SubmissionCard> createState() => _SubmissionCardState();
}

class _SubmissionCardState extends State<_SubmissionCard> {
  late String? _decision = widget.group['needs_decision'] == true ? 'approve' : null;
  final _reason = TextEditingController();
  final Map<String, String> _action = {};
  final Map<String, TextEditingController> _why = {};
  bool _busy = false;
  String? _error;

  List<Map> get _media =>
      [for (final m in (widget.group['media'] as List)) if (m is Map) m];
  List<Map> get _pending => [for (final m in _media) if (m['status'] == 'pending') m];

  @override
  void initState() {
    super.initState();
    for (final m in _pending) {
      _action['${m['id']}'] = 'approve';
      _why['${m['id']}'] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    for (final c in _why.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _templatesFor(String key) => widget.templates[key] ?? const [];

  Widget _reasonField(TextEditingController c, List<String> templates, String hint) {
    return Column(children: [
      DropdownButtonFormField<String>(
        isExpanded: true,
        value: null,
        hint: const Text('Pick a template'),
        items: [for (final t in templates) DropdownMenuItem(value: t, child: Text(t, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => setState(() => c.text = v ?? c.text),
      ),
      TextField(controller: c, maxLength: 280, decoration: InputDecoration(hintText: hint)),
    ]);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.api.request('POST', '/api/v1/contributions/review/', body: {
        'target_type': widget.group['target_type'],
        'target_id': widget.group['target_id'],
        'decision': _decision,
        'reason': _reason.text.trim(),
        'media': [
          for (final m in _pending)
            {
              'id': m['id'],
              'action': _action['${m['id']}'],
              'reason': _why['${m['id']}']!.text.trim(),
            }
        ],
      });
      if (res.statusCode != 200) {
        var detail = 'Could not save the decision.';
        try {
          detail = '${(jsonDecode(res.body) as Map)['detail']}';
        } catch (_) {}
        throw Exception(detail);
      }
      await widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('Moderation')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final isPlace = g['target_type'] == 'place';
    final typeKey = isPlace ? 'place' : 'road_report';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${g['label']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${g['target_type']}'.replaceAll('_', ' ') + ' - by ${g['author']}',
              style: Theme.of(context).textTheme.bodySmall),
          if ('${g['detail']}'.isNotEmpty) Text('${g['detail']}'),
          if (isPlace && g['needs_decision'] == true) ...[
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'approve', label: Text('Approve place')),
                ButtonSegment(value: 'reject', label: Text('Reject place')),
              ],
              selected: {_decision ?? 'approve'},
              onSelectionChanged: (v) => setState(() => _decision = v.first),
            ),
            if (_decision == 'reject') _reasonField(_reason, _templatesFor('place'), 'Reason shown to the author'),
          ],
          if (!isPlace)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _decision == 'reject',
              onChanged: (v) => setState(() => _decision = v == true ? 'reject' : null),
              title: const Text('Hide this report as well'),
            ),
          if (!isPlace && _decision == 'reject')
            _reasonField(_reason, _templatesFor(typeKey), 'Reason shown to the author'),
          if (_media.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text('Pictures and videos (${_media.length})', style: Theme.of(context).textTheme.labelLarge)),
              if (_pending.length > 1) ...[
                TextButton(
                    onPressed: () => setState(() {
                          for (final m in _pending) {
                            _action['${m['id']}'] = 'approve';
                          }
                        }),
                    child: const Text('Approve all')),
                TextButton(
                    onPressed: () => setState(() {
                          for (final m in _pending) {
                            _action['${m['id']}'] = 'reject';
                          }
                        }),
                    child: const Text('Reject all')),
              ],
            ]),
            for (final m in _media) _mediaRow(m),
          ],
          if (_error != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: TextStyle(color: Colors.red.shade700))),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _busy || (_decision == null && _pending.isEmpty) ? null : _save,
              child: Text(_busy ? 'Saving...' : 'Save decision'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _mediaRow(Map m) {
    final id = '${m['id']}';
    final pending = m['status'] == 'pending';
    final rejecting = _action[id] == 'reject';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 72,
              height: 54,
              child: Stack(fit: StackFit.expand, children: [
                Image.network('${m['thumb_url']}', fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
                if (m['kind'] == 'video') const Center(child: Icon(Icons.play_circle_fill, color: Colors.white)),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${m['owner']} - ${m['status_label']}${'${m['review_note'] ?? ''}'.isEmpty ? '' : ' - ${m['review_note']}'}',
                style: Theme.of(context).textTheme.bodySmall),
          ),
          if (pending)
            ToggleButtons(
              isSelected: [!rejecting, rejecting],
              constraints: const BoxConstraints(minHeight: 32, minWidth: 40),
              onPressed: (i) => setState(() => _action[id] = i == 0 ? 'approve' : 'reject'),
              children: const [Icon(Icons.check, size: 18), Icon(Icons.close, size: 18)],
            ),
        ]),
        if (pending && rejecting) _reasonField(_why[id]!, _templatesFor('media'), 'Reason for this file'),
      ]),
    );
  }
}
