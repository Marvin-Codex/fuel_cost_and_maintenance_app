import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/map/map_api.dart';
import '../features/trips/trip_share_api.dart';

/// Make, copy and withdraw read-only links to a trip's trail.
/// The link is only shown right after creating it.
class ShareTripSheet extends StatefulWidget {
  const ShareTripSheet({super.key, required this.tripId, required this.api});

  final String tripId;
  final TripShareApi api;

  @override
  State<ShareTripSheet> createState() => _ShareTripSheetState();
}

class _ShareTripSheetState extends State<ShareTripSheet> {
  static const _durations = {1: '1 hour', 24: '24 hours', 168: '7 days', 720: '30 days'};

  List<TripShare> _shares = const [];
  int _hours = 24;
  bool _trim = true;
  bool _places = false;
  bool _busy = false;
  String? _link;
  String? _note;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _msg(Object e) =>
      e is MapApiException ? e.message : 'Something went wrong. Try again.';

  Future<void> _load() async {
    try {
      final list = await widget.api.list(widget.tripId);
      if (mounted) setState(() => _shares = list.where((s) => s.active).toList());
    } catch (e) {
      if (mounted) setState(() => _note = _msg(e));
    }
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final s = await widget.api.create(widget.tripId,
          hours: _hours, trimEnds: _trim, showPlaces: _places);
      if (mounted) setState(() => _link = s.url);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _note = _msg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(TripShare s) async {
    try {
      await widget.api.revoke(widget.tripId, s.id);
      if (mounted) setState(() => _link = null);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _note = _msg(e));
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link!));
    if (mounted) setState(() => _note = 'Link copied.');
  }

  String _when(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Share this trip', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Anyone with the link can watch the route replay. They cannot sign in, '
              'edit, or see the vehicle, fuel or driver details.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _hours,
              decoration: const InputDecoration(labelText: 'Link works for'),
              items: [
                for (final e in _durations.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _hours = v ?? _hours),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _trim,
              title: const Text('Hide the first and last 250 m (home, office)'),
              onChanged: (v) => setState(() => _trim = v ?? true),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _places,
              title: const Text('Show start and destination names'),
              onChanged: (v) => setState(() => _places = v ?? false),
            ),
            FilledButton(
              onPressed: _busy ? null : _create,
              child: Text(_busy ? 'Creating…' : 'Create link'),
            ),
            if (_link != null) ...[
              const SizedBox(height: 12),
              SelectableText(_link!),
              Row(children: [
                TextButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy'),
                ),
                Expanded(
                  child: Text(
                    'Copy it now. For security the link is not shown again.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ]),
            ],
            if (_note != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_note!),
              ),
            for (final s in _shares)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('Expires ${_when(s.expiresAt)}'),
                subtitle: Text('${s.viewCount} view${s.viewCount == 1 ? '' : 's'}'),
                trailing: TextButton(
                  onPressed: () => _revoke(s),
                  child: const Text('Revoke'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
