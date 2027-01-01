import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Permanently deletes the signed-in account after a retyped random text and the password.
/// Returns true once the server has deleted it.
Future<bool> showDeleteAccountDialog(BuildContext context, ApiService api) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteAccountDialog(api: api),
  );
  return result ?? false;
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.api});
  final ApiService api;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _typed = TextEditingController();
  final _password = TextEditingController();
  Map<String, dynamic>? _challenge;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _typed.addListener(() => setState(() {}));
    _password.addListener(() => setState(() {}));
    _start();
  }

  @override
  void dispose() {
    _typed.dispose();
    _password.dispose();
    super.dispose();
  }

  static String _errorOf(String body, String fallback) {
    try {
      final d = jsonDecode(body);
      if (d is Map) {
        if (d['detail'] != null) return d['detail'].toString();
        for (final v in d.values) {
          return (v is List && v.isNotEmpty ? v.first : v).toString();
        }
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _start() async {
    try {
      final res = await widget.api.request('POST', '/api/v1/auth/delete-account/challenge/', body: {});
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() => _challenge = jsonDecode(res.body) as Map<String, dynamic>);
      } else {
        setState(() => _error = _errorOf(res.body, 'Could not start account deletion.'));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'You need an internet connection to delete your account.');
    }
  }

  List<String> get _blockers =>
      ((_challenge?['blockers'] as List?) ?? const []).map((e) => e.toString()).toList();

  bool get _matches =>
      _challenge != null && _typed.text.trim().toUpperCase() == _challenge!['code'].toString();

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.api.request('POST', '/api/v1/auth/delete-account/', body: {
        'token': _challenge!['token'],
        'typed': _typed.text.trim(),
        'password': _password.text,
      });
      if (!mounted) return;
      if (res.statusCode == 204 || res.statusCode == 200) {
        Navigator.pop(context, true);
        return;
      }
      setState(() => _error = _errorOf(res.body, 'Could not delete your account.'));
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Try again when you are online.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final danger = theme.colorScheme.error;
    Widget bullet(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('•  '),
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          ]),
        );
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: danger),
        title: const Text('Delete your account?'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('This is permanent. Here is exactly what will happen:',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              bullet('You are signed out everywhere and can never sign in to this account again.'),
              bullet('Deleted for good: your profile and picture, vehicles, fuel records, trips and their share links, service records and reminders, trackers you added, and notifications. Data stored on this phone is erased too.'),
              bullet('Deleted for good: the places, road reports, reviews, votes, pictures and videos you added to the community map. Reviews other people left on your places go with them.'),
              bullet('Deleted for good: your payment screenshots. Payment records (amount, reference, dates) are kept without your name. A paid package ends with no refund.'),
              bullet('Not deleted: the moderation activity log (no longer linked to you) and backups, which are overwritten after a short time.'),
              bullet('If you are an organization\'s only owner, hand over ownership first.'),
              const SizedBox(height: 8),
              if (_challenge == null && _error == null) const LinearProgressIndicator(),
              if (_blockers.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: danger.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_blockers.join('\n'), style: TextStyle(color: danger)),
                ),
              if (_challenge != null && _blockers.isEmpty) ...[
                Text.rich(TextSpan(children: [
                  const TextSpan(text: 'To confirm, type  '),
                  TextSpan(
                    text: _challenge!['code'].toString(),
                    style: TextStyle(color: danger, fontWeight: FontWeight.bold, letterSpacing: 3, fontSize: 18),
                  ),
                ])),
                TextField(
                  controller: _typed,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(labelText: 'Type the text above'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Your password'),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: TextStyle(color: danger)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Keep my account'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: danger),
            onPressed: (_busy || _blockers.isNotEmpty || !_matches || _password.text.isEmpty) ? null : _delete,
            child: Text(_busy ? 'Deleting…' : 'Permanently delete'),
          ),
        ],
      ),
    );
  }
}
