import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/offline_notice.dart';

String formatWhen(Object? iso) {
  final t = DateTime.tryParse('$iso')?.toLocal();
  if (t == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${m[t.month - 1]} ${t.year}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// Pop-up with an item's details and its full history (added, edited, reviewed, flagged,
/// suggested, appealed). [type] is place or road_report.
Future<void> showItemHistory(BuildContext context, ApiService api, String type, String id) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => _HistoryBody(api: api, type: type, id: id, controller: controller),
    ),
  );
}

class _HistoryBody extends StatefulWidget {
  const _HistoryBody({required this.api, required this.type, required this.id, required this.controller});
  final ApiService api;
  final String type;
  final String id;
  final ScrollController controller;

  @override
  State<_HistoryBody> createState() => _HistoryBodyState();
}

class _HistoryBodyState extends State<_HistoryBody> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.api.request('GET', '/api/v1/contributions/${widget.type}/${widget.id}/');
      if (res.statusCode != 200) throw Exception('Could not load the details.');
      if (mounted) setState(() => _data = Map<String, dynamic>.from(jsonDecode(res.body) as Map));
    } catch (e) {
      if (mounted) {
        setState(() => _error = looksOffline(e)
            ? offlineMessage('Details')
            : e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Color _tone(String tone) => switch (tone) {
        'ok' => Colors.green.shade700,
        'bad' => Colors.red.shade700,
        'warn' => Colors.orange.shade800,
        _ => Colors.blue.shade600,
      };

  @override
  Widget build(BuildContext context) {
    if (_error != null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)));
    final d = _data;
    if (d == null) return const Center(child: CircularProgressIndicator());
    final media = [for (final m in (d['media'] as List? ?? const [])) if (m is Map) m];
    final trail = [for (final e in (d['trail'] as List? ?? const [])) if (e is Map) e];
    final text = Theme.of(context).textTheme;
    return ListView(controller: widget.controller, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
      Text('${d['label']}', style: text.titleLarge),
      Text(
          '${d['target_type'] == 'place' ? 'Place' : 'Road report'} - ${d['status_label']} - added by ${d['author']} - ${formatWhen(d['created_at'])}',
          style: text.bodySmall),
      if ('${d['detail'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${d['detail']}')),
      if ('${d['review_note'] ?? ''}'.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Reason: ${d['review_note']}')),
      if (media.isNotEmpty) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: 82,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final m in media)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(children: [
                    Image.network('${m['thumb_url']}', width: 110, height: 82, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 110, child: Icon(Icons.broken_image_outlined))),
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                            color: m['status'] == 'rejected' || m['status'] == 'hidden'
                                ? Colors.red.shade700
                                : m['status'] == 'approved'
                                    ? Colors.green.shade700
                                    : Colors.black54,
                            borderRadius: BorderRadius.circular(10)),
                        child: Text('${m['status_label']}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      Text('History', style: text.titleMedium),
      const SizedBox(height: 8),
      for (var i = 0; i < trail.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 24,
              child: Column(children: [
                Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: _tone('${trail[i]['tone']}'), shape: BoxShape.circle)),
                if (i < trail.length - 1) Expanded(child: Container(width: 2, color: Colors.grey.shade400)),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${trail[i]['title']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                      '${formatWhen(trail[i]['at'])}${trail[i]['by'] != null ? ' - ${trail[i]['by']}' : ''}',
                      style: text.bodySmall),
                  if ('${trail[i]['detail'] ?? ''}'.isNotEmpty) Text('${trail[i]['detail']}'),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}
