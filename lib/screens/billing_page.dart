import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';

/// Package, usage, payments and history for the active workspace. Payments are manual:
/// the customer pays a mobile-money number, then sends the reference and up to five
/// screenshots; staff approve or reject (with a reason) and the package changes.
class BillingPage extends StatefulWidget {
  const BillingPage({super.key, required this.api});

  final ApiService api;

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;
  Map<String, dynamic>? _choice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.api.request('GET', '/api/v1/billing/');
      if (res.statusCode == 200) {
        if (!mounted) return;
        setState(() {
          _data = jsonDecode(res.body) as Map<String, dynamic>;
          _error = null;
        });
      } else {
        setState(() => _error = _message(res.body, 'Could not load billing.'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Cannot reach the server. Check your connection.');
      }
    }
  }

  static String _message(String body, String fallback) {
    try {
      final d = jsonDecode(body);
      if (d is Map) {
        final detail = d['detail'];
        if (detail is String) return detail;
        for (final v in d.values) {
          if (v is String) return v;
          if (v is List && v.isNotEmpty && v.first is String) {
            return v.first as String;
          }
        }
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _downgrade(bool schedule) async {
    setState(() => _busy = true);
    final res = await widget.api
        .request(schedule ? 'POST' : 'DELETE', '/api/v1/billing/downgrade/');
    if (res.statusCode >= 300 && mounted) {
      setState(() => _error = _message(res.body, 'Could not change this.'));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  String _money(num amount, String currency) {
    final s = amount.round().toString();
    final grouped = s.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return '$currency $grouped';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: const Text('Billing')),
      body: data == null
          ? Center(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center))
                  : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  _current(data),
                  const SizedBox(height: 12),
                  _usage(data),
                  const SizedBox(height: 12),
                  if (data['pending'] != null) _pending(data['pending']),
                  if (_choice != null)
                    _PayForm(
                      api: widget.api,
                      plan: _choice!,
                      pay: Map<String, dynamic>.from(data['pay'] as Map),
                      money: _money,
                      onCancel: () => setState(() => _choice = null),
                      onDone: () {
                        setState(() => _choice = null);
                        _load();
                      },
                    )
                  else
                    ..._plans(data),
                  const SizedBox(height: 12),
                  _requests(data),
                  const SizedBox(height: 12),
                  _history(data),
                ],
              ),
            ),
    );
  }

  Widget _current(Map<String, dynamic> d) {
    final plan = d['plan'] as Map;
    final theme = Theme.of(context);
    final scheduled = d['scheduled_plan'] as String?;
    final expires = d['expires_at'] as String?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Current package', style: theme.textTheme.labelMedium),
          Text('${plan['name']}', style: theme.textTheme.headlineSmall),
          if (expires != null)
            Text(
                'Active until ${_day(expires)}${d['days_left'] != null ? ' · ${d['days_left']} days left' : ''}')
          else
            Text(plan['monthly'] == 0 ? 'Free package' : 'No expiry date'),
          if (scheduled != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Moves to $scheduled when this period ends. Your data stays; vehicles beyond the new limit become read-only.',
                  style: TextStyle(color: theme.colorScheme.tertiary)),
            ),
          const SizedBox(height: 8),
          if (scheduled != null)
            OutlinedButton(
                onPressed: _busy ? null : () => _downgrade(false),
                child: const Text('Keep my package'))
          else if (expires != null)
            OutlinedButton(
                onPressed: _busy ? null : () => _confirmDowngrade(),
                child: const Text('Downgrade to Free')),
        ]),
      ),
    );
  }

  Future<void> _confirmDowngrade() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Downgrade to Free?'),
        content: const Text(
            'Your package will not renew and moves to Free when the current period ends.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Downgrade')),
        ],
      ),
    );
    if (ok == true) await _downgrade(true);
  }

  String _day(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return iso;
    return '${d.day}/${d.month}/${d.year}';
  }

  static const _limitLabels = {
    'vehicles': 'Vehicles',
    'members': 'Members',
    'devices': 'Telemetry devices',
    'share_links': 'Active share links',
    'drivers': 'Assigned drivers',
  };

  Widget _usage(Map<String, dynamic> d) {
    final limits = Map<String, dynamic>.from(d['limits'] as Map);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Usage', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final e in limits.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text(_limitLabels[e.key] ?? e.key)),
                Text(
                    '${(e.value as Map)['used']} / ${(e.value as Map)['limit'] ?? 'Unlimited'}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _pending(Map p) => Card(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
              'Payment waiting for review: ${p['plan_name']} · ${p['months']} month(s) · ref ${p['reference']}. You will be notified when it is reviewed.'),
        ),
      );

  List<Widget> _plans(Map<String, dynamic> d) {
    final pending = d['pending'] != null;
    return [
      for (final raw in d['plans'] as List)
        Builder(builder: (context) {
          final p = Map<String, dynamic>.from(raw as Map);
          final limits = Map<String, dynamic>.from(p['limits'] as Map);
          return Card(
            shape: p['is_current'] == true
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                        color: Theme.of(context).colorScheme.primary))
                : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p['name']}',
                        style: Theme.of(context).textTheme.titleMedium),
                    Text(
                        p['contact_sales'] == true
                            ? 'Contact us'
                            : (p['monthly'] as num) > 0
                                ? '${_money(p['monthly'] as num, '${p['currency']}')} / month'
                                : 'Free',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if ((p['description'] as String?)?.isNotEmpty ?? false)
                      Text('${p['description']}',
                          style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    for (final e in limits.entries)
                      Text(
                          '• ${e.value ?? 'Unlimited'} ${(_limitLabels[e.key] ?? e.key).toLowerCase()}'),
                    for (final f in (p['features'] as List).cast<String>())
                      if (_featureLabels.containsKey(f))
                        Text('• ${_featureLabels[f]}'),
                    const SizedBox(height: 8),
                    if (p['purchasable'] == true)
                      FilledButton(
                        onPressed:
                            pending ? null : () => setState(() => _choice = p),
                        child: Text(p['is_current'] == true ? 'Renew' : 'Choose'),
                      )
                    else if (p['is_current'] == true)
                      const Text('Current'),
                  ]),
            ),
          );
        }),
    ];
  }

  static const _featureLabels = {
    'predictions.use': 'Fuel predictions',
    'analytics.export': 'Report export (PDF/CSV)',
    'costs.view': 'Cost dashboard & vehicle comparison',
    'fuel.alerts': 'Fuel anomaly alerts',
    'trips.share': 'Trip sharing links',
    'reminders.push': 'Push reminders',
    'telemetry.manage': 'OBD / telemetry gateway',
    'members.manage': 'Team members',
  };

  Widget _requests(Map<String, dynamic> d) {
    final list = (d['requests'] as List).cast<Map>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Payments', style: Theme.of(context).textTheme.titleMedium),
          if (list.isEmpty) const Text('No payments yet.'),
          for (final r in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${r['plan_name']} · ${r['months']} mo · ${_money(r['amount'] as num, '${r['currency']}')}'),
              subtitle: Text(
                  '${_day('${r['created_at']}')} · ref ${r['reference']}'
                  '${(r['review_message'] as String).isNotEmpty ? '\n${r['review_message']}' : ''}'),
              isThreeLine: (r['review_message'] as String).isNotEmpty,
              trailing: Chip(label: Text('${r['status']}')),
            ),
        ]),
      ),
    );
  }

  Widget _history(Map<String, dynamic> d) {
    final list = (d['history'] as List).cast<Map>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Package history',
              style: Theme.of(context).textTheme.titleMedium),
          if (list.isEmpty) const Text('No changes yet.'),
          for (final c in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${c['kind_label']}${c['from_plan'] != null || c['to_plan'] != null ? ' · ${c['from_plan'] ?? '—'} → ${c['to_plan'] ?? '—'}' : ''}'),
              subtitle: Text(
                  '${_day('${c['created_at']}')}${c['note'] != '' ? ' · ${c['note']}' : ''}'),
            ),
        ]),
      ),
    );
  }
}

class _PayForm extends StatefulWidget {
  const _PayForm({
    required this.api,
    required this.plan,
    required this.pay,
    required this.money,
    required this.onCancel,
    required this.onDone,
  });

  final ApiService api;
  final Map<String, dynamic> plan;
  final Map<String, dynamic> pay;
  final String Function(num, String) money;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  @override
  State<_PayForm> createState() => _PayFormState();
}

class _PayFormState extends State<_PayForm> {
  final _phone = TextEditingController();
  final _reference = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _images = [];
  int _months = 1;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _reference.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final room = 5 - _images.length;
    if (room <= 0) return;
    final picked = await _picker.pickMultiImage(
        limit: room, maxWidth: 1600, imageQuality: 85);
    if (picked.isEmpty) return;
    setState(() => _images.addAll(picked.take(room)));
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final files = <({String field, String filename, List<int> bytes})>[];
      for (final x in _images) {
        files.add((field: 'images', filename: x.name, bytes: await x.readAsBytes()));
      }
      final res = await widget.api.postMultipart('/api/v1/billing/requests/', {
        'plan': '${widget.plan['key']}',
        'months': '$_months',
        'payer_phone': _phone.text.trim(),
        'amount_paid': _amount.text.trim(),
        'reference': _reference.text.trim(),
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      }, files);
      if (res.statusCode == 201) {
        widget.onDone();
        return;
      }
      setState(() => _error =
          _BillingPageState._message(res.body, 'The payment was not accepted.'));
    } catch (_) {
      setState(() => _error = 'Could not send. Check your connection and retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthly = widget.plan['monthly'] as num;
    final currency = '${widget.plan['currency']}';
    final number = '${widget.pay['number'] ?? ''}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pay for ${widget.plan['name']}',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
              '1. Send ${widget.money(monthly * _months, currency)} by mobile money to:'),
          SelectableText(
              number.isEmpty ? 'the number the administrator will provide' : number,
              style: Theme.of(context).textTheme.titleLarge),
          if ('${widget.pay['name'] ?? ''}'.isNotEmpty)
            Text('${widget.pay['name']}'),
          const SizedBox(height: 6),
          const Text(
              '2. Enter the details below and attach up to 5 screenshots of the payment message.\n3. We check it and activate your package; you will be notified.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _months,
            decoration: const InputDecoration(labelText: 'Months'),
            items: [
              for (final m in [1, 2, 3, 6, 12])
                DropdownMenuItem(
                    value: m,
                    child: Text(
                        '$m ${m == 1 ? 'month' : 'months'} — ${widget.money(monthly * m, currency)}')),
            ],
            onChanged: (v) => setState(() => _months = v ?? 1),
          ),
          TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Phone number you paid from')),
          TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Amount you sent ($currency)')),
          TextField(
              controller: _reference,
              decoration: const InputDecoration(
                  labelText: 'Transaction reference / ID')),
          TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)')),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < _images.length; i++)
              Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: FutureBuilder<Uint8List>(
                    future: _images[i].readAsBytes(),
                    builder: (context, snap) => snap.hasData
                        ? Image.memory(snap.data!,
                            width: 72, height: 72, fit: BoxFit.cover)
                        : const SizedBox(width: 72, height: 72),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: InkWell(
                    onTap: () => setState(() => _images.removeAt(i)),
                    child: const CircleAvatar(
                        radius: 10, child: Icon(Icons.close, size: 12)),
                  ),
                ),
              ]),
            if (_images.length < 5)
              OutlinedButton.icon(
                  onPressed: _pick,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text('Screenshots (${_images.length}/5)')),
          ]),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
            const SizedBox(width: 8),
            FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Sending…' : 'Submit payment')),
          ]),
        ]),
      ),
    );
  }
}
