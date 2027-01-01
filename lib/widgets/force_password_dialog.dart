import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Shown when an admin issued a temporary password: the person must choose their own before
/// anything else works. Returns true once changed, false if they chose to sign out instead.
Future<bool> showForcePasswordDialog(BuildContext context, ApiService api) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ForcePasswordDialog(api: api),
  );
  return result ?? false;
}

class _ForcePasswordDialog extends StatefulWidget {
  const _ForcePasswordDialog({required this.api});
  final ApiService api;

  @override
  State<_ForcePasswordDialog> createState() => _ForcePasswordDialogState();
}

class _ForcePasswordDialogState extends State<_ForcePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  static String _errorOf(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map) {
        if (d['detail'] != null) return d['detail'].toString();
        for (final v in d.values) {
          return (v is List && v.isNotEmpty ? v.first : v).toString();
        }
      }
    } catch (_) {}
    return 'Unable to change your password.';
  }

  Future<void> _save() async {
    if (_next.text.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (_next.text != _again.text) {
      setState(() => _error = 'The new passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.api.request('POST', '/api/v1/auth/password/', body: {
        'current_password': _current.text,
        'new_password': _next.text,
      });
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final access = data['access'] as String?;
        if (access != null) {
          await widget.api.storeTokens(access, data['refresh'] as String?);
        }
        if (mounted) Navigator.pop(context, true);
      } else {
        setState(() => _error = _errorOf(res.body));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Try again when you are online.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Choose a new password'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('You signed in with a temporary password. Set your own to continue.'),
              const SizedBox(height: 12),
              TextField(
                controller: _current,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Temporary password'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _next,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password (8+ characters)'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _again,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Repeat new password'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Sign out'),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Saving…' : 'Save and continue'),
          ),
        ],
      ),
    );
  }
}
