import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/vehicle.dart';
import '../services/access.dart';
import '../services/api_service.dart';

class TelemetryPage extends StatefulWidget {
  const TelemetryPage({
    super.key,
    required this.api,
    required this.vehicle,
    required this.access,
  });

  final ApiService api;
  final Vehicle? vehicle;
  final Access access;

  @override
  State<TelemetryPage> createState() => _TelemetryPageState();
}

class _TelemetryPageState extends State<TelemetryPage> {
  static const _periods = <String, Duration>{
    'Last hour': Duration(hours: 1),
    'Last 24 hours': Duration(hours: 24),
    'Last 7 days': Duration(days: 7),
  };

  Map<String, dynamic>? _latest;
  List<Map<String, dynamic>> _history = const [];
  List<Map<String, dynamic>> _devices = const [];
  String _periodLabel = 'Last hour';
  String? _error;
  bool _loading = true;
  bool _requestInProgress = false;
  bool _registering = false;
  String? _revokingDeviceId;
  String? _provisionedToken;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_load(includeHistory: true));
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_load()),
    );
  }

  @override
  void didUpdateWidget(covariant TelemetryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicle?.id != widget.vehicle?.id) {
      _latest = null;
      _history = const [];
      _devices = const [];
      unawaited(_load(includeHistory: true));
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool includeHistory = false}) async {
    final vehicle = widget.vehicle;
    if (vehicle == null || _requestInProgress) return;
    _requestInProgress = true;
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.api.fetchLatestTelemetry(vehicle.id),
        includeHistory
            ? widget.api.fetchTelemetryHistory(
                vehicleId: vehicle.id,
                period: _periods[_periodLabel]!,
              )
            : Future.value(_history),
        widget.access.can(Permission.telemetryManage)
            ? widget.api.listTelemetryDevices(vehicle.id)
            : Future.value(<Map<String, dynamic>>[]),
      ]);
      if (!mounted || widget.vehicle?.id != vehicle.id) return;
      setState(() {
        _latest = results[0] as Map<String, dynamic>?;
        _history = results[1] as List<Map<String, dynamic>>;
        _devices = results[2] as List<Map<String, dynamic>>;
        _error = _latest == null
            ? 'Telemetry is unavailable. Check your connection and access.'
            : null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Telemetry request failed: $error');
    } finally {
      _requestInProgress = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _registerDevice() async {
    final nameController = TextEditingController(text: 'Vehicle gateway');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Register gateway'),
        content: TextField(
          controller: nameController,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Gateway name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, nameController.text.trim()),
            child: const Text('Create credential'),
          ),
        ],
      ),
    );
    nameController.dispose();
    if (name == null || name.isEmpty || widget.vehicle == null) return;

    setState(() => _registering = true);
    try {
      final result = await widget.api.registerTelemetryDevice(
        vehicleId: widget.vehicle!.id,
        name: name,
      );
      if (!mounted) return;
      final token = result?['token']?.toString();
      if (token == null || token.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gateway registration was denied.')),
        );
        return;
      }
      setState(() => _provisionedToken = token);
      await _showDeviceCredential(token);
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not register gateway: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  Future<void> _showDeviceCredential(String token) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Copy device credential now'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This credential is shown once. Store it securely in the gateway; revoke and replace it if lost.',
              ),
              const SizedBox(height: 12),
              SelectableText(token),
              const SizedBox(height: 12),
              const Text(
                'Send measured samples to /api/v1/telemetry/ingest/ with the Telemetry authorization scheme. Use the supported signal codes listed below.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (mounted) setState(() => _provisionedToken = null);
  }

  Future<void> _revokeDevice(String deviceId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke gateway?'),
        content: const Text(
            'This device will no longer be able to submit telemetry.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _revokingDeviceId = deviceId);
    try {
      final revoked = await widget.api.revokeTelemetryDevice(deviceId);
      if (!mounted) return;
      if (!revoked) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gateway could not be revoked.')),
        );
      } else {
        await _load();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not revoke gateway: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _revokingDeviceId = null);
    }
  }

  String _formatTime(dynamic value) {
    if (value == null) return 'Not received yet';
    final parsed = DateTime.tryParse(value.toString())?.toLocal();
    return parsed?.toString().split('.').first ?? 'Time unavailable';
  }

  String _formatValue(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value');
    return number == null ? 'Unavailable' : number.toStringAsFixed(2);
  }

  double _getFuelLevel(List<Map<String, dynamic>> readings) {
    for (final reading in readings) {
      final code = reading['code']?.toString().toLowerCase() ?? '';
      if (code == 'fuel_level' || code == 'fuel' || code == 'fuel_tank_level') {
        final value = reading['value'];
        final numValue =
            value is num ? value.toDouble() : double.tryParse('$value');
        if (numValue != null) {
          return numValue.clamp(0.0, 1.0);
        }
      }
    }
    return 0.0;
  }


  @override
  Widget build(BuildContext context) {
    final vehicle = widget.vehicle;
    final readings = (_latest?['readings'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    final supportedSignals = (_latest?['supported_signals'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    final activeDevices =
        _devices.where((device) => device['revoked_at'] == null).toList();
    final connectionStatus =
        (_latest?['connection_status'] ?? 'not_paired').toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Telemetry',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(vehicle?.name ?? 'Select a vehicle to view live telemetry.'),
        const SizedBox(height: 12),
        if (vehicle == null)
          const Text('Add or select a vehicle to continue.')
        else ...[
          AppCard(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    connectionStatus == 'online'
                        ? Icons.sensors
                        : Icons.sensors_off_outlined,
                  ),
                  title: Text(switch (connectionStatus) {
                    'online' => 'Gateway online',
                    'awaiting_data' =>
                      'Gateway registered, awaiting first data',
                    'disconnected' => 'Gateway offline',
                    _ => 'No gateway paired',
                  }),
                  subtitle: Text(
                    'Last contact: ${_formatTime(_latest?['device']?['last_seen_at'])}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Refresh telemetry',
                    onPressed: _loading
                        ? null
                        : () => unawaited(_load(includeHistory: true)),
                    icon: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                  ),
                ),
                // Fuel level gauge
                if (readings.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: GaugeRing(
                            value: _getFuelLevel(readings),
                            centerText:
                                '${(_getFuelLevel(readings) * 100).toStringAsFixed(0)}%',
                            size: 64,
                            color: _getFuelLevel(readings) > 0.2
                                ? AppColors.ok
                                : AppColors.warn,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Fuel Level',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge),
                              Text(
                                '${(_getFuelLevel(readings) * 100).toStringAsFixed(0)}%',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: tabularFigures,
                                        color: _getFuelLevel(readings) > 0.2
                                            ? AppColors.ok
                                            : AppColors.warn),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          const SectionHeader('Latest readings'),
          if (readings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_loading
                  ? 'Checking for received signals…'
                  : 'No vehicle readings have been received.'),
            )
          else
            for (final reading in readings)
              AppCard(
                child: ListTile(
                  title:
                      Text((reading['label'] ?? reading['code']).toString()),
                  subtitle: Text(
                    '${_formatTime(reading['observed_at'])}${reading['stale'] == true ? ' • Stale' : ''}',
                  ),
                  trailing: Text(
                    '${_formatValue(reading['value'])} ${reading['unit'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: SectionHeader('Reading history'),
              ),
              DropdownButton<String>(
                value: _periodLabel,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _periodLabel = value);
                    unawaited(_load(includeHistory: true));
                  }
                },
                items: _periods.keys
                    .map((label) => DropdownMenuItem(
                          value: label,
                          child: Text(label),
                        ))
                    .toList(),
              ),
            ],
          ),
          if (_history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No stored samples in this period.'),
            )
          else
            for (final reading in _history)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text((reading['label'] ?? reading['code']).toString()),
                subtitle: Text(_formatTime(reading['observed_at'])),
                trailing: Text(
                  '${_formatValue(reading['value'])} ${reading['unit'] ?? ''}',
                ),
              ),
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const SectionHeader('Supported signal codes'),
            children: [
              for (final signal in supportedSignals)
                ListTile(
                  dense: true,
                  title: Text((signal['label'] ?? signal['code']).toString()),
                  subtitle: Text(
                    '${signal['code']} • PID ${signal['pid']}',
                  ),
                  trailing: Text((signal['unit'] ?? '').toString()),
                ),
            ],
          ),
          if (widget.access.can(Permission.telemetryManage)) ...[
            const SizedBox(height: 8),
            const SectionHeader('Gateway management'),
            FilledButton.icon(
              onPressed: _registering ? null : _registerDevice,
              icon: const Icon(Icons.add_link),
              label:
                  Text(_registering ? 'Registering…' : 'Register gateway'),
            ),
            for (final device in activeDevices)
              AppCard(
                child: ListTile(
                  title: Text((device['name'] ?? 'Gateway').toString()),
                  subtitle: Text(
                    'Last contact: ${_formatTime(device['last_seen_at'])}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Revoke gateway',
                    onPressed: _revokingDeviceId == device['id']?.toString()
                        ? null
                        : () => _revokeDevice(device['id'].toString()),
                    icon: _revokingDeviceId == device['id']?.toString()
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.link_off),
                  ),
                ),
              ),
          ],
          if (_provisionedToken != null)
            const Text(
                'Credential was displayed once and is no longer retained.'),
        ],
      ],
    );
  }
}
