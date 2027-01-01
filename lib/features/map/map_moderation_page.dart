import 'dart:async';
import 'dart:convert';
import '../../widgets/offline_notice.dart';
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import 'incident_stats_page.dart';
import '../../screens/item_history_sheet.dart';
import 'map_api.dart';
import 'map_models.dart';

/// Search / filter / sort / page state shared by every moderation queue. Filter keys are the
/// API's own parameter names.
class _Q {
  _Q({this.q = '', Map<String, String>? filters, this.sort = '', this.page = 1})
      : filters = filters ?? {};
  String q;
  Map<String, String> filters;
  String sort;
  int page;

  _Q copy({String? q, Map<String, String>? filters, String? sort, int? page}) => _Q(
      q: q ?? this.q, filters: filters ?? {...this.filters}, sort: sort ?? this.sort, page: page ?? this.page);

  Map<String, String> get params => {
        if (q.isNotEmpty) 'q': q,
        if (sort.isNotEmpty) 'sort': sort,
        'page': '$page',
        for (final e in filters.entries) if (e.value.isNotEmpty) e.key: e.value,
      };
}

class _FilterSpec {
  const _FilterSpec(this.key, this.label, this.options);
  final String key;
  final String label;
  final List<(String, String)> options;
}

/// Search box plus filter and sort dropdowns; every change goes back to page 1.
class _QueueControls extends StatefulWidget {
  const _QueueControls({
    required this.query,
    required this.onChanged,
    this.filters = const [],
    this.sorts = const [],
    this.hint = 'Search',
  });
  final _Q query;
  final void Function(_Q) onChanged;
  final List<_FilterSpec> filters;
  final List<(String, String)> sorts;
  final String hint;

  @override
  State<_QueueControls> createState() => _QueueControlsState();
}

class _QueueControlsState extends State<_QueueControls> {
  late final _text = TextEditingController(text: widget.query.q);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  Widget _drop(String label, String value, List<(String, String)> options, void Function(String) on) {
    return DropdownButton<String>(
      value: options.any((o) => o.$1 == value) ? value : options.first.$1,
      isDense: true,
      underline: const SizedBox.shrink(),
      hint: Text(label),
      items: [for (final o in options) DropdownMenuItem(value: o.$1, child: Text(o.$2))],
      onChanged: (v) => on(v ?? ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(children: [
        TextField(
          controller: _text,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search),
            hintText: widget.hint,
            suffixIcon: _text.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _text.clear();
                      widget.onChanged(q.copy(q: '', page: 1));
                    }),
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 400),
                () => widget.onChanged(q.copy(q: v.trim(), page: 1)));
            setState(() {});
          },
          onSubmitted: (v) => widget.onChanged(q.copy(q: v.trim(), page: 1)),
        ),
        if (widget.filters.isNotEmpty || widget.sorts.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in widget.filters) ...[
                _drop(f.label, q.filters[f.key] ?? '', f.options,
                    (v) => widget.onChanged(q.copy(filters: {...q.filters, f.key: v}, page: 1))),
                const SizedBox(width: 16),
              ],
              if (widget.sorts.isNotEmpty)
                _drop('Sort', q.sort, widget.sorts, (v) => widget.onChanged(q.copy(sort: v, page: 1))),
            ]),
          ),
      ]),
    );
  }
}

class _PagerBar extends StatelessWidget {
  const _PagerBar({required this.meta, required this.onPage});
  final PageMeta? meta;
  final void Function(int) onPage;

  @override
  Widget build(BuildContext context) {
    final m = meta;
    if (m == null) return const SizedBox.shrink();
    if (m.pages <= 1) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Text('${m.count} ${m.count == 1 ? 'result' : 'results'}',
            style: Theme.of(context).textTheme.bodySmall),
      );
    }
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(
          tooltip: 'Previous page',
          onPressed: m.page > 1 ? () => onPage(m.page - 1) : null,
          icon: const Icon(Icons.chevron_left)),
      Text('Page ${m.page} of ${m.pages} - ${m.count} results'),
      IconButton(
          tooltip: 'Next page',
          onPressed: m.page < m.pages ? () => onPage(m.page + 1) : null,
          icon: const Icon(Icons.chevron_right)),
    ]);
  }
}

const _typeOptions = [
  ('', 'All types'),
  ('place', 'Places'),
  ('review', 'Reviews'),
  ('road_report', 'Road reports'),
];
const _newestFirst = [('newest', 'Newest first'), ('oldest', 'Oldest first')];
const _oldestFirst = [('oldest', 'Oldest first'), ('newest', 'Newest first')];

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
  _Q _query = _Q(sort: 'newest');
  PageMeta? _meta;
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
      final content = await widget.api
          .request('GET', '/api/v1/community-hidden/', query: _query.params);
      if (content.statusCode != 200) throw Exception('Could not load hidden content.');
      final contentBody = jsonDecode(content.body) as Map;
      final items = _maps(contentBody['results']);
      if (mounted) {
        setState(() {
          _items = items;
          _meta = PageMeta.from(contentBody);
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search hidden content',
        query: _query,
        filters: const [_FilterSpec('type', 'Type', [..._typeOptions, ('media', 'Pictures and videos')])],
        sorts: _newestFirst + const [('label', 'Name A-Z')],
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
              leading: item['thumb_url'] != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network('${item['thumb_url']}',
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)))
                  : null,
              title: Text('${item['label']}'),
              isThreeLine: item['parent'] != null,
              subtitle: Text([
                _labels[item['target_type']] ?? '',
                if (detail.isNotEmpty) detail,
                if (item['expired'] == true) 'already expired',
                if (item['parent'] != null) '\nOn: ${item['parent']}',
                if (item['uploaded_at'] != null)
                  '\nUploaded ${_when(item['uploaded_at'])} - ${'${item['label']}'.split(' ').first} ${item['decided_at'] != null ? _when(item['decided_at']) : '(date not recorded)'}',
                if ('${item['note'] ?? ''}'.isNotEmpty) '\nReason: ${item['note']}',
              ].where((s) => s.isNotEmpty).join(' · ').replaceAll(' · \n', '\n')),
              trailing: TextButton(onPressed: () => _restore(item), child: const Text('Unhide')),
            ),
          );
        },
      ),
    );
  }
}

String _when(Object? iso) {
  final t = DateTime.tryParse('$iso')?.toLocal();
  if (t == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  return '${t.day} ${m[t.month - 1]} ${t.year}, $hh:$mm';
}

class _FlagsQueue extends StatefulWidget {
  const _FlagsQueue({super.key, required this.api});
  final ApiService api;

  @override
  State<_FlagsQueue> createState() => _FlagsQueueState();
}

class _FlagsQueueState extends State<_FlagsQueue> {
  _Q _query = _Q(sort: 'newest');
  PageMeta? _meta;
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
      final items = await _map.openFlags(query: _query.params);
      if (mounted) {
        setState(() {
          _items = items;
          _meta = _map.lastMeta;
        });
      }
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search notes or reporter',
        query: _query,
        filters: const [_FilterSpec('target_type', 'Type', _typeOptions), _FilterSpec('reason', 'Reason', [('', 'Any reason'), ('spam', 'Spam or fake'), ('wrong_info', 'Wrong information'), ('closed', 'Closed'), ('offensive', 'Offensive'), ('duplicate', 'Duplicate'), ('other', 'Other')])],
        sorts: _newestFirst,
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
  _Q _query = _Q(sort: 'newest');
  PageMeta? _meta;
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
      final items = await _map.auditLog(query: _query.params);
      if (mounted) {
        setState(() {
          _items = items;
          _meta = _map.lastMeta;
        });
      }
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search action, item or moderator',
        query: _query,
        filters: const [_FilterSpec('action', 'Action', [('', 'All actions'), ('place', 'Places'), ('media', 'Pictures and videos'), ('road_report', 'Road reports'), ('review', 'Reviews'), ('flag', 'Flags'), ('appeal', 'Appeals')])],
        sorts: _newestFirst,
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
  _Q _query = _Q(sort: 'oldest');
  PageMeta? _meta;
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
      final items = await _map.pendingEdits(query: _query.params);
      if (mounted) {
        setState(() {
          _items = items;
          _meta = _map.lastMeta;
        });
      }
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search place or suggester',
        query: _query,
        filters: const <_FilterSpec>[],
        sorts: _oldestFirst,
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
  _Q _query = _Q(sort: 'oldest', filters: {'status': 'open'});
  PageMeta? _meta;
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
      final res = await widget.api.request('GET', '/api/v1/appeals/queue/', query: _query.params);
      if (res.statusCode != 200) throw Exception('Could not load appeals.');
      final body = jsonDecode(res.body) as Map;
      final data = body['results'] as List? ?? const [];
      if (mounted) {
        setState(() {
          _meta = PageMeta.from(body);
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search label, message or person',
        query: _query,
        filters: const [_FilterSpec('status', 'Status', [('open', 'Open'), ('restored', 'Accepted'), ('denied', 'Declined'), ('all', 'All')]), _FilterSpec('type', 'Type', [..._typeOptions, ('media', 'Pictures and videos')])],
        sorts: _oldestFirst,
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
                  Text("${'${a['target_type']}'.replaceAll('_', ' ')} · from ${a['user']}",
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
  _Q _query = _Q(sort: 'oldest');
  PageMeta? _meta;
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
      final res = await widget.api
          .request('GET', '/api/v1/contributions/submissions/', query: _query.params);
      if (res.statusCode != 200) throw Exception('Could not load submissions.');
      final body = jsonDecode(res.body) as Map;
      final templates = <String, List<String>>{};
      (body['templates'] as Map? ?? const {}).forEach((k, v) {
        templates['$k'] = [for (final t in (v as List)) '$t'];
      });
      if (mounted) {
        setState(() {
          _meta = PageMeta.from(body);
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

  void _setQuery(_Q q) {
    _query = q;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _QueueControls(
        hint: 'Search name, author or details',
        query: _query,
        filters: const [_FilterSpec('type', 'Type', [('', 'Places and reports'), ('place', 'Places'), ('road_report', 'Road reports')]), _FilterSpec('kind', 'Needs', [('', 'Everything'), ('with_media', 'Has new media'), ('decision', 'Place awaiting decision')])],
        sorts: const [('oldest', 'Oldest first'), ('newest', 'Newest first'), ('most_media', 'Most new media'), ('author', 'Author A-Z')],
        onChanged: _setQuery,
      ),
      Expanded(child: _body(context)),
      _PagerBar(meta: _meta, onPage: (p) => _setQuery(_query.copy(page: p))),
    ]);
  }

  Widget _body(BuildContext context) {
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
      const SizedBox(height: 14),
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
          Text("${'${g['target_type']}'.replaceAll('_', ' ')} - by ${g['author']}",
              style: Theme.of(context).textTheme.bodySmall),
          if ('${g['detail']}'.isNotEmpty) Text('${g['detail']}'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: () => showItemHistory(context, widget.api, '${g['target_type']}', '${g['target_id']}'),
                child: const Text('History')),
          ),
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
