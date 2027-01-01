import '../widgets/offline_notice.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import '../widgets/contact_sales_sheet.dart';

/// Package, usage, payments and history for the active workspace. Payments are manual:
/// the customer pays a mobile-money number, then sends the reference and up to five
/// screenshots; staff approve or reject (with a reason) and the package changes.
class BillingPage extends StatefulWidget {
  const BillingPage({super.key, required this.api, this.welcome = false});

  final ApiService api;

  /// Shown right after sign-up: explains the Free start and lets the person skip.
  final bool welcome;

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
        setState(() => _error = offlineMessage('Billing'));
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

  static const _gap = SizedBox(height: 12);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.welcome ? 'Choose your package' : 'Billing'),
        actions: [
          if (widget.welcome)
            TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Skip')),
        ],
      ),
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  const OfflineBanner('Billing', margin: EdgeInsets.only(bottom: 8)),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ),
                  if (widget.welcome) ...[_welcomeCard(), _gap],
                  _hero(data),
                  _gap,
                  if (data['pending'] != null) ...[_pending(data['pending']), _gap],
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
                  else ...[
                    _sectionTitle('Packages'),
                    ..._plans(data),
                  ],
                  if (widget.welcome && _choice == null) ...[
                    _gap,
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Continue with Free for now'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _requests(data),
                  _gap,
                  _history(data),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _welcomeCard() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.celebration_outlined, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Welcome! You're starting on the Free package",
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
                'Free covers one vehicle with fuel, trips and service tracking. Want more vehicles, reports and alerts? Pick a package below, or skip and upgrade any time from your profile.',
                style: theme.textTheme.bodySmall),
          ]),
        ),
      ]),
    );
  }

  /// Current package, how long it lasts, and how much of each limit is used.
  Widget _hero(Map<String, dynamic> d) {
    final plan = d['plan'] as Map;
    final theme = Theme.of(context);
    final scheduled = d['scheduled_plan'] as String?;
    final expires = d['expires_at'] as String?;
    final daysLeft = d['days_left'];
    final limits = Map<String, dynamic>.from(d['limits'] as Map);
    final onGrad = theme.colorScheme.onPrimary;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.colorScheme.primary, theme.colorScheme.tertiary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('CURRENT PACKAGE',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: onGrad.withOpacity(0.8), letterSpacing: 1.2)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: onGrad.withOpacity(0.18),
                borderRadius: BorderRadius.circular(20)),
            child: Text(
                expires == null
                    ? (plan['monthly'] == 0 ? 'Free' : 'No expiry')
                    : (daysLeft != null ? '$daysLeft days left' : 'Active'),
                style: theme.textTheme.labelSmall?.copyWith(color: onGrad)),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${plan['name']}',
            style: theme.textTheme.headlineMedium
                ?.copyWith(color: onGrad, fontWeight: FontWeight.w700)),
        if (expires != null)
          Text('Active until ${_day(expires)}',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: onGrad.withOpacity(0.9))),
        if (scheduled != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'Moves to $scheduled when this period ends. Your data stays; vehicles beyond the new limit become read-only.',
                style: theme.textTheme.bodySmall?.copyWith(color: onGrad)),
          ),
        const SizedBox(height: 16),
        for (final e in limits.entries) _usageBar(e.key, e.value as Map, onGrad),
        if (scheduled != null || expires != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: scheduled != null
                ? TextButton(
                    style: TextButton.styleFrom(foregroundColor: onGrad),
                    onPressed: _busy ? null : () => _downgrade(false),
                    child: const Text('Keep my package'))
                : TextButton(
                    style: TextButton.styleFrom(foregroundColor: onGrad),
                    onPressed: _busy ? null : _confirmDowngrade,
                    child: const Text('Downgrade to Free')),
          ),
        ],
      ]),
    );
  }

  Widget _usageBar(String key, Map v, Color onGrad) {
    final limit = v['limit'] as num?;
    final used = (v['used'] as num?) ?? 0;
    final frac = limit == null || limit == 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(_limitLabels[key] ?? key,
                  style: TextStyle(color: onGrad.withOpacity(0.9)))),
          Text('$used / ${limit ?? '∞'}',
              style: TextStyle(color: onGrad, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: limit == null ? 0.04 : frac,
            minHeight: 6,
            backgroundColor: onGrad.withOpacity(0.2),
            valueColor: AlwaysStoppedAnimation(
                frac >= 1 ? Colors.amberAccent : onGrad),
          ),
        ),
      ]),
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

  Widget _pending(Map p) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          const Icon(Icons.hourglass_top_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
                'Payment waiting for review: ${p['plan_name']} · ${p['months']} month(s) · ref ${p['reference']}. You will be notified when it is reviewed.'),
          ),
        ]),
      );

  List<Widget> _plans(Map<String, dynamic> d) {
    final pending = d['pending'] != null;
    final theme = Theme.of(context);
    final plans = (d['plans'] as List).cast<Map>();
    return [
      for (var i = 0; i < plans.length; i++)
        Builder(builder: (context) {
          final p = Map<String, dynamic>.from(plans[i]);
          final limits = Map<String, dynamic>.from(p['limits'] as Map);
          final isCurrent = p['is_current'] == true;
          final price = p['contact_sales'] == true
              ? 'Contact us'
              : (p['monthly'] as num) > 0
                  ? _money(p['monthly'] as num, '${p['currency']}')
                  : 'Free';
          final perMonth = p['contact_sales'] != true && (p['monthly'] as num) > 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isCurrent
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: isCurrent ? 2 : 1,
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('${p['name']}',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                if (isCurrent)
                  Chip(
                      label: const Text('Current'),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: theme.colorScheme.primaryContainer),
              ]),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(price,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(color: theme.colorScheme.primary)),
                if (perMonth)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 3),
                    child: Text('/ month', style: theme.textTheme.bodySmall),
                  ),
              ]),
              if ((p['description'] as String?)?.isNotEmpty ?? false) ...[
                const SizedBox(height: 6),
                Text('${p['description']}', style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
              for (final e in limits.entries)
                _tick('${e.value ?? 'Unlimited'} ${(_limitLabels[e.key] ?? e.key).toLowerCase()}'),
              for (final f in (p['features'] as List).cast<String>())
                if (_featureLabels.containsKey(f)) _tick(_featureLabels[f]!),
              if (p['contact_sales'] == true) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.support_agent),
                    onPressed: () => showContactSales(context, widget.api,
                        planKey: '${p['key']}', planName: '${p['name']}'),
                    label: const Text('Contact sales'),
                  ),
                ),
              ],
              if (p['purchasable'] == true) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: pending ? null : () => setState(() => _choice = p),
                    child: Text(isCurrent ? 'Renew' : 'Choose ${p['name']}'),
                  ),
                ),
              ],
            ]),
          );
        }),
    ];
  }

  Widget _tick(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_circle_outline,
              size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );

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

  Color _statusColor(String status, ColorScheme c) => switch (status) {
        'approved' => Colors.green,
        'rejected' => c.error,
        _ => Colors.orange,
      };

  Widget _requests(Map<String, dynamic> d) {
    final list = (d['requests'] as List).cast<Map>();
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text('Payments (${list.length})'),
        initiallyExpanded: list.isNotEmpty && list.length <= 3,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (list.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('No payments yet.')),
          for (final r in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${r['plan_name']} · ${r['months']} mo · ${_money(r['amount'] as num, '${r['currency']}')}'),
              subtitle: Text(
                  '${_day('${r['created_at']}')} · ref ${r['reference']}'
                  '${(r['review_message'] as String).isNotEmpty ? '\n${r['review_message']}' : ''}'),
              isThreeLine: (r['review_message'] as String).isNotEmpty,
              trailing: Text('${r['status']}'.toUpperCase(),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _statusColor('${r['status']}', Theme.of(context).colorScheme))),
            ),
        ],
      ),
    );
  }

  Widget _history(Map<String, dynamic> d) {
    final list = (d['history'] as List).cast<Map>();
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text('Package history (${list.length})'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (list.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('No changes yet.')),
          for (final c in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${c['kind_label']}${c['from_plan'] != null || c['to_plan'] != null ? ' · ${c['from_plan'] ?? '—'} → ${c['to_plan'] ?? '—'}' : ''}'),
              subtitle: Text(
                  '${_day('${c['created_at']}')}${c['note'] != '' ? ' · ${c['note']}' : ''}'),
            ),
        ],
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
      setState(() => _error = offlineMessage('Sending a payment'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthly = widget.plan['monthly'] as num;
    final currency = '${widget.plan['currency']}';
    final number = '${widget.pay['number'] ?? ''}';
    final theme = Theme.of(context);
    const gap = SizedBox(height: 16);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pay for ${widget.plan['name']}', style: theme.textTheme.titleLarge),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withOpacity(0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Step 1 · Send ${widget.money(monthly * _months, currency)} by mobile money to',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              SelectableText(
                  number.isEmpty ? 'the number the administrator will provide' : number,
                  style: theme.textTheme.headlineSmall),
              if ('${widget.pay['name'] ?? ''}'.isNotEmpty) Text('${widget.pay['name']}'),
            ]),
          ),
          const SizedBox(height: 14),
          Text(
              'Step 2 · Enter the details and attach up to 5 screenshots of the payment message.\nStep 3 · We check it and activate your package; you will be notified.',
              style: theme.textTheme.bodySmall),
          gap,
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
          gap,
          TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Phone number you paid from')),
          gap,
          TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Amount you sent ($currency)')),
          gap,
          TextField(
              controller: _reference,
              decoration: const InputDecoration(
                  labelText: 'Transaction reference / ID')),
          gap,
          TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)')),
          gap,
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
