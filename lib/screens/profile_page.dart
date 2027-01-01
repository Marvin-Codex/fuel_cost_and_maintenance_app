import '../widgets/offline_notice.dart';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';

import '../services/access.dart';
import '../widgets/delete_account_dialog.dart';
import '../services/api_service.dart';

/// The signed-in user's account: details, password, devices, package, and sign out.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.api,
    required this.access,
    required this.onSignOut,
    required this.onOpenBilling,
    required this.onAccountDeleted,
  });

  final ApiService api;
  final Access access;
  final Future<void> Function() onSignOut;
  final VoidCallback onOpenBilling;

  /// Called after the server deleted the account: wipe this phone and sign out.
  final Future<void> Function() onAccountDeleted;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();

  Map<String, dynamic>? _profile;
  bool _picBusy = false;

  Future<void> _pictureMenu() async {
    final hasPicture = ApiService.avatarUrl.value != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          if (hasPicture)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove picture'),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _picBusy = true);
    try {
      if (choice == 'remove') {
        await widget.api.removeAvatar();
      } else {
        final file = await ImagePicker().pickImage(
            source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
            maxWidth: 1024,
            imageQuality: 85);
        if (file != null) {
          await widget.api.uploadAvatar(await file.readAsBytes(), file.name);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _picBusy = false);
    }
  }
  List<Map<String, dynamic>>? _sessions;
  String? _loadError;
  String? _detailsMsg;
  bool _detailsOk = false;
  String? _pwMsg;
  bool _pwOk = false;
  String? _sessionMsg;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _current, _next, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  /// First error text in a DRF error body, else [fallback].
  static String _errorOf(String body, String fallback) {
    try {
      String? walk(Object? v) {
        if (v is String) return v;
        if (v is List) return v.map(walk).whereType<String>().firstOrNull;
        if (v is Map) return v.values.map(walk).whereType<String>().firstOrNull;
        return null;
      }

      return walk(jsonDecode(body)) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _load() async {
    try {
      final profile =
          await widget.api.fetchUserProfile() ?? await widget.api.getCachedUserProfile();
      if (!mounted) return;
      if (profile == null) {
        setState(() => _loadError = 'Connect to the internet to see your profile.');
      } else {
        _fill(profile);
      }
    } catch (_) {
      final cached = await widget.api.getCachedUserProfile();
      if (!mounted) return;
      if (cached != null) {
        _fill(cached);
      } else {
        setState(() => _loadError = 'Connect to the internet to see your profile.');
      }
    }
    await _loadSessions();
  }

  void _fill(Map<String, dynamic> profile) {
    setState(() {
      _profile = profile;
      _first.text = '${profile['first_name'] ?? ''}';
      _last.text = '${profile['last_name'] ?? ''}';
      _email.text = '${profile['email'] ?? ''}';
    });
  }

  Future<void> _loadSessions() async {
    try {
      final res = await widget.api.request('GET', '/api/v1/auth/sessions/');
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body) as List;
        setState(() => _sessions = data.whereType<Map<String, dynamic>>().toList());
      }
    } catch (_) {
      // Offline: the devices card simply stays hidden.
    }
  }

  bool get _dirty {
    final p = _profile;
    if (p == null) return false;
    return '${p['first_name'] ?? ''}' != _first.text.trim() ||
        '${p['last_name'] ?? ''}' != _last.text.trim() ||
        '${p['email'] ?? ''}' != _email.text.trim();
  }

  Future<void> _saveDetails() async {
    setState(() {
      _busy = true;
      _detailsMsg = null;
    });
    try {
      final res = await widget.api.request('PATCH', '/api/v1/auth/me/', body: {
        'first_name': _first.text.trim(),
        'last_name': _last.text.trim(),
        'email': _email.text.trim(),
      });
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await widget.api.cacheUserProfile(data);
        _fill(data);
        setState(() {
          _detailsOk = true;
          _detailsMsg = 'Profile saved.';
        });
      } else {
        setState(() {
          _detailsOk = false;
          _detailsMsg = _errorOf(res.body, 'Unable to save your profile.');
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _detailsOk = false;
          _detailsMsg = 'No connection. Try again when you are online.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePassword() async {
    if (_next.text != _again.text) {
      setState(() {
        _pwOk = false;
        _pwMsg = 'The new passwords do not match.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _pwMsg = null;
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
        _current.clear();
        _next.clear();
        _again.clear();
        setState(() {
          _pwOk = true;
          _pwMsg = 'Password changed. Your other devices were signed out.';
        });
        await _loadSessions();
      } else {
        setState(() {
          _pwOk = false;
          _pwMsg = _errorOf(res.body, 'Unable to change your password.');
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _pwOk = false;
          _pwMsg = 'No connection. Try again when you are online.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(String id) async {
    try {
      await widget.api.request('DELETE', '/api/v1/auth/sessions/$id/');
      await _loadSessions();
    } catch (_) {
      if (mounted) setState(() => _sessionMsg = 'Unable to sign that device out.');
    }
  }

  Future<void> _revokeOthers() async {
    try {
      final res = await widget.api.request('POST', '/api/v1/auth/sessions/revoke-others/', body: {});
      if (res.statusCode == 200) {
        final n = (jsonDecode(res.body) as Map)['signed_out'] ?? 0;
        if (mounted) setState(() => _sessionMsg = 'Signed out $n other device(s).');
      }
      await _loadSessions();
    } catch (_) {
      if (mounted) setState(() => _sessionMsg = 'Unable to sign out the other devices.');
    }
  }

  Future<void> _confirmSignOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
            'Records saved on this phone stay here. Anything not yet uploaded syncs after you sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (yes != true) return;
    // End this device's session on the server too (best effort; offline just signs out locally).
    final current = _sessions?.where((s) => s['current'] == true).firstOrNull;
    if (current != null) {
      try {
        await widget.api.request('DELETE', '/api/v1/auth/sessions/${current['id']}/');
      } catch (_) {}
    }
    await widget.onSignOut();
    if (mounted) Navigator.of(context).pop();
  }

  String _when(Object? iso) {
    final at = DateTime.tryParse('$iso')?.toLocal();
    if (at == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final access = widget.access;
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const OfflineBanner('Your profile', margin: EdgeInsets.only(bottom: 12)),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_loadError!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          Card(
            child: ListTile(
              leading: ValueListenableBuilder<String?>(
                valueListenable: ApiService.avatarUrl,
                builder: (_, url, __) => GestureDetector(
                  onTap: _picBusy ? null : _pictureMenu,
                  child: CircleAvatar(
                    radius: 24,
                    backgroundImage: url == null ? null : NetworkImage(url),
                    child: url == null
                        ? const Icon(Icons.add_a_photo_outlined)
                        : null,
                  ),
                ),
              ),
              title: Text('${_profile?['username'] ?? '...'}'),
              subtitle: Text([
                if (access.workspaceName != null) access.workspaceName!,
                if (access.roleLabel != null) access.roleLabel!,
                if (access.planName != null) '${access.planName} package',
              ].join(' · ')),
              trailing: TextButton(
                onPressed: widget.onOpenBilling,
                child: const Text('Package'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('Your details', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _first,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'First name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _last,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Last name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
            onChanged: (_) => setState(() {}),
          ),
          if (_detailsMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_detailsMsg!,
                  style: TextStyle(color: _detailsOk ? null : theme.colorScheme.error)),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _dirty && !_busy ? _saveDetails : null,
              child: const Text('Save changes'),
            ),
          ),
          const Divider(height: 32),
          Text('Change password', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _current,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Current password'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _next,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password (8+ characters)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _again,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Repeat new password'),
          ),
          if (_pwMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_pwMsg!, style: TextStyle(color: _pwOk ? null : theme.colorScheme.error)),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _busy ? null : _changePassword,
              child: const Text('Update password'),
            ),
          ),
          if (_sessions != null) ...[
            const Divider(height: 32),
            Row(children: [
              Expanded(child: Text('Signed-in devices', style: theme.textTheme.titleMedium)),
              TextButton(
                onPressed: _sessions!.length > 1 ? _revokeOthers : null,
                child: const Text('Sign out others'),
              ),
            ]),
            if (_sessionMsg != null) Text(_sessionMsg!),
            for (final s in _sessions!)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(s['current'] == true ? Icons.smartphone : Icons.devices_other),
                title: Text('${s['device']}${s['current'] == true ? ' (this device)' : ''}'),
                subtitle: Text('Last active ${_when(s['last_seen_at'])}'),
                trailing: s['current'] == true
                    ? null
                    : TextButton(onPressed: () => _revoke('${s['id']}'), child: const Text('Sign out')),
              ),
          ],
          const Divider(height: 32),
          OutlinedButton.icon(
            onPressed: _confirmSignOut,
            icon: const Icon(Icons.logout_outlined),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _deleteAccount,
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete account'),
            style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final deleted = await showDeleteAccountDialog(context, widget.api);
    if (!deleted) return;
    await widget.onAccountDeleted();
    if (mounted) Navigator.of(context).pop();
  }
}
