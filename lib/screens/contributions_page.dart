import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'item_history_sheet.dart';
import '../widgets/offline_notice.dart';

/// Everything the person added to the community map: places and road reports, each with the
/// pictures/videos that came with it, the moderators' decisions and reasons, and appeals.
class ContributionsPage extends StatefulWidget {
  const ContributionsPage({super.key, required this.api});
  final ApiService api;

  @override
  State<ContributionsPage> createState() => _ContributionsPageState();
}

class _ContributionsPageState extends State<ContributionsPage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.request('GET', '/api/v1/contributions/');
      if (res.statusCode != 200) throw Exception('Could not load your contributions.');
      if (mounted) {
        setState(() {
          _data = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('My contributions')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _appeal(String type, String id) async {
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
      final res = await widget.api.request('POST', '/api/v1/appeals/',
          body: {'target_type': type, 'target_id': id, 'message': message});
      if (res.statusCode != 201) {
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
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(problem ?? 'Appeal sent. You will see the answer here.')));
    if (problem == null) _load();
  }

  Future<void> _send(Future<dynamic> Function() call, String done) async {
    String? problem;
    try {
      final res = await call();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        try {
          final body = jsonDecode(res.body) as Map;
          problem = '${body['detail'] ?? body.values.first}';
        } catch (_) {
          problem = 'That did not work.';
        }
      }
    } catch (e) {
      problem = looksOffline(e) ? offlineMessage('My contributions') : 'That did not work.';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem ?? done)));
    if (problem == null) _load();
  }

  Future<void> _delete(Map item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${item['label']}"?'),
        content: const Text('Its pictures and videos and its history go with it. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await _send(() => widget.api.request('DELETE', '/api/v1/contributions/${item['target_type']}/${item['target_id']}/'), 'Deleted.');
  }

  Future<void> _switch(Map item, String action) async {
    final deactivate = action == 'deactivate';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(deactivate ? 'Deactivate "${item['label']}"?' : 'Reactivate "${item['label']}"?'),
        content: Text(deactivate
            ? 'It disappears from the map but stays in your contributions. You can reactivate it later.'
            : 'It goes back on the map.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(deactivate ? 'Deactivate' : 'Reactivate')),
        ],
      ),
    );
    if (ok != true) return;
    await _send(() => widget.api.request('POST', '/api/v1/contributions/${item['target_type']}/${item['target_id']}/$action/'),
        deactivate ? 'Deactivated.' : 'Reactivated.');
  }

  Future<void> _removeMedia(Map m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this file?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await _send(() => widget.api.request('DELETE', '/api/v1/media/${m['id']}/'), 'Removed.');
  }

  /// Edit directly (still waiting for review) or, once reviewed, send an edit suggestion.
  Future<void> _edit(Map item, {required bool suggest}) async {
    final isPlace = item['target_type'] == 'place';
    final fields = isPlace
        ? {'name': 'Name', 'description': 'Description', 'address_text': 'Address', 'phone': 'Phone'}
        : {'note': 'Note'};
    final controllers = {
      for (final k in fields.keys)
        k: TextEditingController(text: suggest ? '' : (k == 'name' ? '${item['label']}' : k == 'note' ? '${item['detail'] ?? ''}' : ''))
    };
    final why = TextEditingController();
    final theme = Theme.of(context);
    final go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(suggest ? 'Suggest an edit' : 'Edit', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              suggest
                  ? 'Leave a field blank to keep it as it is. A moderator reviews your suggestion.'
                  : 'Changes are saved right away while this is waiting for review.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            for (final e in fields.entries) ...[
              TextField(
                controller: controllers[e.key],
                textCapitalization: e.key == 'phone' ? TextCapitalization.none : TextCapitalization.sentences,
                keyboardType: e.key == 'phone' ? TextInputType.phone : (e.key == 'description' || e.key == 'note') ? TextInputType.multiline : TextInputType.text,
                minLines: e.key == 'description' || e.key == 'note' ? 3 : 1,
                maxLines: e.key == 'description' || e.key == 'note' ? 5 : 1,
                decoration: InputDecoration(labelText: e.value, alignLabelWithHint: true),
              ),
              const SizedBox(height: 16),
            ],
            if (suggest) ...[
              TextField(
                controller: why,
                maxLength: 280,
                minLines: 2,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Why? (optional)', alignLabelWithHint: true),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(suggest ? 'Send suggestion' : 'Save'))),
            ]),
          ]),
        ),
      ),
    );
    if (go != true) return;
    final body = <String, dynamic>{
      for (final e in controllers.entries)
        if (!suggest || e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()
    };
    if (suggest) {
      body['note'] = why.text.trim();
      await _send(() => widget.api.request('POST', '/api/v1/places/${item['target_id']}/edits/', body: body),
          'Suggestion sent. A moderator will review it.');
    } else {
      await _send(() => widget.api.request('PATCH', '/api/v1/contributions/${item['target_type']}/${item['target_id']}/', body: body), 'Saved.');
    }
  }

  Color _statusColor(String status) => switch (status) {
        'approved' || 'active' || 'resolved' => Colors.green.shade700,
        'hidden' || 'rejected' => Colors.red.shade700,
        _ => Colors.orange.shade800,
      };

  Widget _appealBlock(Map item, String type, String id) {
    final appeal = item['appeal'];
    final children = <Widget>[];
    if (appeal is Map) {
      final status = '${appeal['status']}';
      final response = '${appeal['response'] ?? ''}';
      children.add(Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              status == 'open'
                  ? 'Appeal sent - waiting for a moderator'
                  : status == 'restored'
                      ? 'Appeal accepted'
                      : 'Appeal declined',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('"${appeal['message']}"'),
          if (response.isNotEmpty) Text('Moderator: $response'),
        ]),
      ));
    }
    if (item['can_appeal'] == true) {
      children.add(Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
            onPressed: () => _appeal(type, id),
            child: Text(appeal is Map ? 'Appeal again' : 'Appeal')),
      ));
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  Widget _media(Map m) {
    final status = '${m['status']}';
    final note = '${m['review_note'] ?? ''}';
    return SizedBox(
      width: 150,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ColorFiltered(
                colorFilter: (status == 'rejected' || status == 'hidden')
                    ? const ColorFilter.mode(Colors.grey, BlendMode.saturation)
                    : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                child: Image.network('${m['thumb_url']}', fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
              ),
            ),
            if (m['kind'] == 'video')
              const Positioned.fill(child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 36))),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: _statusColor(status), borderRadius: BorderRadius.circular(10)),
                child: Text('${m['status_label']}', style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          ]),
        ),
        if (note.isNotEmpty && status != 'approved')
          Text('Reason: $note', style: Theme.of(context).textTheme.bodySmall),
        if (m['can_delete'] == true)
          TextButton(onPressed: () => _removeMedia(m), child: const Text('Remove')),
        _appealBlock(m, 'media', '${m['id']}'),
      ]),
    );
  }

  Widget _card(Map item) {
    final media = [for (final m in (item['media'] as List? ?? const [])) if (m is Map) m];
    final mine = item['mine'] == true;
    final status = '${item['status']}';
    final note = '${item['review_note'] ?? ''}';
    final notAccepted =
        media.where((m) => m['status'] == 'rejected' || m['status'] == 'hidden').length;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${item['label']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                    [
                      if ('${item['detail']}'.isNotEmpty) '${item['detail']}',
                      if (!mine) 'pictures you added',
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            if (mine)
              Chip(
                label: Text('${item['status_label']}',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                backgroundColor: _statusColor(status),
                visualDensity: VisualDensity.compact,
              ),
          ]),
          if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Reason: $note')),
          Wrap(spacing: 4, children: [
            TextButton(
                onPressed: () => showItemHistory(context, widget.api, '${item['target_type']}', '${item['target_id']}'),
                child: const Text('Details and history')),
            if (item['can_edit'] == true)
              TextButton(onPressed: () => _edit(item, suggest: false), child: const Text('Edit')),
            if (item['can_deactivate'] == true)
              TextButton(onPressed: () => _switch(item, 'deactivate'), child: const Text('Deactivate')),
            if (item['can_reactivate'] == true)
              TextButton(onPressed: () => _switch(item, 'reactivate'), child: const Text('Reactivate')),
            if (item['can_delete'] == true)
              TextButton(onPressed: () => _delete(item), child: const Text('Delete')),
            if (mine && item['locked'] == true && item['can_suggest'] == true)
              TextButton(onPressed: () => _edit(item, suggest: true), child: const Text('Suggest an edit')),
          ]),
          if (mine && item['locked'] == true && item['can_suggest'] != true && status != 'hidden')
            Text('Editing is locked: a moderator has reviewed this.', style: Theme.of(context).textTheme.bodySmall),
          if (mine) _appealBlock(item, '${item['target_type']}', '${item['target_id']}'),
          if (media.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Pictures and videos${notAccepted > 0 ? ' - $notAccepted not accepted' : ''}',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final m in media) Padding(padding: const EdgeInsets.only(right: 10), child: _media(m)),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _list(String key, String empty) {
    final rows = [for (final i in (_data?[key] as List? ?? const [])) if (i is Map) i];
    if (rows.isEmpty) return ListView(children: [const SizedBox(height: 120), Center(child: Text(empty))]);
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [for (final r in rows) _card(r)]);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My contributions'),
          bottom: const TabBar(tabs: [Tab(text: 'Places'), Tab(text: 'Road reports')]),
        ),
        body: _loading && _data == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _data == null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: TabBarView(children: [
                      _list('places', 'You have not added any places yet.'),
                      _list('reports', 'You have not made any road reports yet.'),
                    ]),
                  ),
      ),
    );
  }
}
