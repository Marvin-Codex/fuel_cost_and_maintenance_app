import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/maintenance_record.dart';
import '../models/vehicle.dart';
import '../services/access.dart';
import '../services/api_service.dart';
import '../services/local_maintenance_store.dart';

class MaintenancePage extends StatefulWidget {
  const MaintenancePage({
    super.key,
    required this.store,
    required this.vehicles,
    required this.vehicleId,
    required this.api,
    required this.access,
    required this.onChanged,
  });

  final LocalMaintenanceStore store;
  final List<Vehicle> vehicles;
  final String? vehicleId;
  final ApiService api;
  final Access access;
  final VoidCallback onChanged;

  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage> {
  static const _allVehicles = '__all_vehicles__';
  List<Map<String, dynamic>> _reminders = const [];
  bool _loadingReminders = false;
  String? _reminderError;
  String? _completingReminderId;
  late String _vehicleFilterId;
  String _periodFilter = 'all';

  @override
  void initState() {
    super.initState();
    _vehicleFilterId = widget.vehicleId ?? _allVehicles;
    _loadReminders();
  }

  @override
  void didUpdateWidget(covariant MaintenancePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicleId != widget.vehicleId) {
      _vehicleFilterId = widget.vehicleId ?? _allVehicles;
      _loadReminders();
    }
  }

  Future<void> _loadReminders() async {
    final id = widget.vehicleId;
    final isRemoteVehicle = id != null &&
        RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(id);
    if (!isRemoteVehicle || !widget.access.can(Permission.maintenanceView)) {
      setState(() {
        _reminders = const [];
        _reminderError = null;
      });
      return;
    }
    setState(() {
      _loadingReminders = true;
      _reminderError = null;
    });
    try {
      final reminders = await widget.api.listMaintenanceReminders(vehicle: id);
      if (!mounted) return;
      setState(() {
        _reminders = reminders
            .where((reminder) =>
                (reminder['computed_status'] ?? reminder['status']) !=
                'completed')
            .toList();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _reminderError = 'Reminders are unavailable offline.');
      }
    } finally {
      if (mounted) setState(() => _loadingReminders = false);
    }
  }

  Future<void> _completeReminder(Map<String, dynamic> reminder) async {
    final id = reminder['id']?.toString();
    if (id == null || !widget.access.can(Permission.maintenanceEdit)) return;
    setState(() => _completingReminderId = id);
    try {
      final completed = await widget.api.completeMaintenanceReminder(id);
      if (!mounted) return;
      if (completed) {
        setState(() =>
            _reminders.removeWhere((item) => item['id'].toString() == id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reminder marked complete.')),
        );
      } else {
        setState(() =>
            _reminderError = 'Could not complete the reminder. Try syncing.');
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _reminderError = 'Could not complete the reminder while offline.');
      }
    } finally {
      if (mounted) setState(() => _completingReminderId = null);
    }
  }

  Future<void> _add() async {
    if (!widget.access.canLogMaintenance) return;
    final serviceTypeController = TextEditingController();
    final odometerController = TextEditingController();
    final costController = TextEditingController();
    final notesController = TextEditingController();
    String? vehicleId =
        widget.vehicles.any((vehicle) => vehicle.id == widget.vehicleId)
            ? widget.vehicleId
            : widget.vehicles.isNotEmpty
                ? widget.vehicles.first.id
                : null;
    DateTime serviceDate = DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Log service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.vehicles.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: vehicleId,
                    items: widget.vehicles
                        .map((v) =>
                            DropdownMenuItem(value: v.id, child: Text(v.name)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => vehicleId = v),
                    decoration: const InputDecoration(labelText: 'Vehicle'),
                  ),
                TextField(
                  controller: serviceTypeController,
                  decoration: const InputDecoration(labelText: 'Service type'),
                ),
                TextField(
                  controller: odometerController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Odometer (km)'),
                ),
                TextField(
                  controller: costController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cost'),
                ),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final record = MaintenanceRecord(
                  id: 'maintenance-${DateTime.now().millisecondsSinceEpoch}',
                  vehicleId: vehicleId ?? '',
                  serviceType: serviceTypeController.text.trim().isEmpty
                      ? 'Service'
                      : serviceTypeController.text.trim(),
                  serviceDate: serviceDate,
                  odometerKm: int.tryParse(odometerController.text.trim()) ?? 0,
                  cost: double.tryParse(costController.text.trim()) ?? 0,
                  notes: notesController.text.trim(),
                );
                widget.store.addRecord(record);
                widget.onChanged();
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = int.tryParse(_periodFilter);
    final cutoff =
        days == null ? null : DateTime.now().subtract(Duration(days: days));
    final records = widget.store.records.where((record) {
      final matchesVehicle = _vehicleFilterId == _allVehicles ||
          record.vehicleId == _vehicleFilterId;
      final matchesPeriod =
          cutoff == null || !record.serviceDate.isBefore(cutoff);
      return matchesVehicle && matchesPeriod;
    }).toList()
      ..sort((a, b) => b.serviceDate.compareTo(a.serviceDate));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Maintenance',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Track service history and upcoming reminders.'),
        const SizedBox(height: 12),
        const SectionHeader('Upcoming reminders'),
        if (_loadingReminders)
          const LinearProgressIndicator()
        else if (_reminderError != null)
          Text(_reminderError!)
        else if (_reminders.isEmpty)
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.event_available_outlined),
            title: Text('No open reminders'),
          )
        else
          for (final reminder in _reminders)
            AppCard(
              child: ListTile(
                leading: Icon(
                  (reminder['computed_status'] ?? reminder['status']) ==
                          'overdue'
                      ? Icons.warning_amber_outlined
                      : Icons.event_note_outlined,
                ),
                title: Text((reminder['service_type'] ?? 'Service').toString()),
                subtitle: Text(_reminderDetail(reminder)),
                trailing: widget.access.can(Permission.maintenanceEdit)
                    ? IconButton(
                        tooltip: 'Mark complete',
                        onPressed:
                            _completingReminderId == reminder['id'].toString()
                                ? null
                                : () => _completeReminder(reminder),
                        icon: _completingReminderId == reminder['id'].toString()
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check_circle_outline),
                      )
                    : null,
              ),
            ),
        const SizedBox(height: 12),
        if (widget.access.canLogMaintenance)
          FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.build_outlined),
            label: const Text('Log service'),
          ),
        const SizedBox(height: 16),
        Text('Service history', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        const SectionHeader('Service history'),
        DropdownButtonFormField<String>(
          value:
              widget.vehicles.any((vehicle) => vehicle.id == _vehicleFilterId)
                  ? _vehicleFilterId
                  : _allVehicles,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Vehicle'),
          items: [
            const DropdownMenuItem(
              value: _allVehicles,
              child: Text('All vehicles'),
            ),
            ...widget.vehicles.map((vehicle) => DropdownMenuItem(
                  value: vehicle.id,
                  child: Text(vehicle.name),
                )),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _vehicleFilterId = value);
          },
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _periodFilter,
          decoration: const InputDecoration(labelText: 'Period'),
          items: const [
            DropdownMenuItem(value: '7', child: Text('Last 7 days')),
            DropdownMenuItem(value: '30', child: Text('Last 30 days')),
            DropdownMenuItem(value: '60', child: Text('Last 60 days')),
            DropdownMenuItem(value: 'all', child: Text('All time')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _periodFilter = value);
          },
        ),
        const SizedBox(height: 8),
        if (records.isEmpty)
          Text(cutoff == null && _vehicleFilterId == _allVehicles
              ? 'No service records yet.'
              : 'No service records match these filters.')
        else
          for (final record in records)
            AppCard(
              child: ListTile(
                leading: const Icon(Icons.build),
                title: Text(record.serviceType),
                subtitle: Text(
                  '${record.serviceDate.toLocal().toString().split(' ').first} • '
                  '${record.odometerKm} km • ${record.cost.toStringAsFixed(2)}',
                ),
              ),
            ),
      ],
    );
  }
}

String _reminderDetail(Map<String, dynamic> reminder) {
  final status =
      (reminder['computed_status'] ?? reminder['status'] ?? 'upcoming')
          .toString()
          .replaceAll('_', ' ');
  final km = reminder['km_remaining'];
  final dueDate = reminder['due_date'];
  final due = km != null ? '$km km remaining' : 'Due ${dueDate ?? 'soon'}';
  return '$status • $due';
}
