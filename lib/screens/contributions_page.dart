import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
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
