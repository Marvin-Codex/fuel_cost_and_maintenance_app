import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

/// "Contact sales": a form the team answers, plus direct WhatsApp / email / call buttons.
Future<void> showContactSales(BuildContext context, ApiService api,
    {String? planKey, String? planName}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _ContactSalesSheet(api: api, planKey: planKey, planName: planName),
    ),
  );
}

class _ContactSalesSheet extends StatefulWidget {
  const _ContactSalesSheet({required this.api, this.planKey, this.planName});
  final ApiService api;
  final String? planKey;
  final String? planName;

  @override
  State<_ContactSalesSheet> createState() => _ContactSalesSheetState();
}

class _ContactSalesSheetState extends State<_ContactSalesSheet> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _org = TextEditingController();
  final _fleet = TextEditingController();
  final _message = TextEditingController();
  String _channel = 'email';
  Map<String, String> _direct = {'email': '', 'phone': '', 'whatsapp': ''};
  String? _error;
  bool _busy = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _message]) {
      c.addListener(() => setState(() {}));
    }
    widget.api.salesChannels().then((d) {
      if (mounted) setState(() => _direct = d);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _org, _fleet, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Could not open that app.')));
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final why = await widget.api.sendSalesInquiry({
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'organization': _org.text.trim(),
      'fleet_size': int.tryParse(_fleet.text.trim()),
      'plan': widget.planKey ?? '',
      'preferred_channel': _channel,
      'message': _message.text.trim(),
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = why;
      _sent = why == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final about = widget.planName ?? 'your packages';
    if (_sent) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_circle, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text('Thank you, we have your message.', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text('We will get back to you by ${_channel == 'phone' ? 'phone call' : _channel}.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ]),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Contact sales', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('Tell us about your fleet and how to reach you. We reply by the channel you choose.',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (_direct['whatsapp']!.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.chat, size: 18),
              label: const Text('WhatsApp'),
              onPressed: () => _open(Uri.parse(
                  'https://wa.me/${_direct['whatsapp']}?text=${Uri.encodeComponent('Hello, I am interested in $about.')}')),
            ),
          if (_direct['email']!.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.email_outlined, size: 18),
              label: const Text('Email'),
              onPressed: () => _open(Uri(scheme: 'mailto', path: _direct['email'], query: 'subject=Enquiry about $about')),
            ),
          if (_direct['phone']!.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.call, size: 18),
              label: const Text('Call'),
              onPressed: () => _open(Uri(scheme: 'tel', path: _direct['phone'])),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name *')),
        TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone / WhatsApp')),
        TextField(controller: _org, decoration: const InputDecoration(labelText: 'Company or organization')),
        TextField(controller: _fleet, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vehicles in your fleet')),
        const SizedBox(height: 12),
        Text('How should we reach you?', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'email', label: Text('Email')),
            ButtonSegment(value: 'phone', label: Text('Call')),
            ButtonSegment(value: 'whatsapp', label: Text('WhatsApp')),
          ],
          selected: {_channel},
          onSelectionChanged: (s) => setState(() => _channel = s.first),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _message,
          maxLines: 4,
          maxLength: 2000,
          decoration: InputDecoration(labelText: 'What do you need? *', hintText: 'About $about'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy || _name.text.trim().isEmpty || _message.text.trim().isEmpty ? null : _send,
            child: Text(_busy ? 'Sending…' : 'Send message'),
          ),
        ),
      ]),
    );
  }
}
