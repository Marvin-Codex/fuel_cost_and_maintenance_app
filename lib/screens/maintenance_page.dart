import '../services/units.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/maintenance_record.dart';
import '../models/vehicle.dart';
import '../services/access.dart';
import '../services/api_service.dart';
import '../services/local_maintenance_store.dart';
import '../features/reminders/reminder_rules.dart';
import '../widgets/controller_owner.dart';
import '../widgets/pull_to_refresh.dart';
import '../widgets/details_sheet.dart';
import '../widgets/service_type_field.dart';

class MaintenancePage extends StatefulWidget {
  const MaintenancePage({
    super.key,
    required this.store,
    required this.vehicles,
    required this.vehicleId,
    required this.api,
    required this.access,
    required this.onChanged,
    this.onSync,
  });

  final LocalMaintenanceStore store;
  final List<Vehicle> vehicles;
  final String? vehicleId;
  final ApiService api;
  final Access access;
  final VoidCallback onChanged;

  /// Sends what is saved on this phone to the server (so reminders can roll forward).
  final Future<void> Function()? onSync;

  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage>
    with SingleTickerProviderStateMixin {
  static const _allVehicles = '__all_vehicles__';
  List<Map<String, dynamic>> _reminders = const [];
  bool _loadingReminders = false;
  String? _reminderError;
  String? _completingReminderId;
  late String _vehicleFilterId;
  String _periodFilter = 'all';
  String _reminderStatus = 'all'; // all | overdue | upcoming
  String _reminderType = 'all';
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _vehicleFilterId = widget.vehicleId ?? _allVehicles;
    _loadReminders();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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

  Future<void> _deleteReminder(Map<String, dynamic> reminder) async {
    final id = reminder['id']?.toString();
    if (id == null || !widget.access.can(Permission.maintenanceDelete)) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: Text(
            'The ${reminder['service_type'] ?? 'service'} reminder will be removed. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _completingReminderId = id);
    try {
      final ok = await widget.api.deleteMaintenanceReminder(id);
      if (!mounted) return;
      if (ok) {
        setState(() =>
            _reminders.removeWhere((item) => item['id'].toString() == id));
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Reminder deleted.')));
      } else {
        setState(
            () => _reminderError = 'Could not delete the reminder. Try again.');
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _reminderError = 'Could not delete the reminder while offline.');
      }
    } finally {
      if (mounted) setState(() => _completingReminderId = null);
    }
  }

  Future<void> _dismissReminder(Map<String, dynamic> reminder) async {
    final id = reminder['id']?.toString();
    if (id == null || !widget.access.can(Permission.maintenanceEdit)) return;
    setState(() => _completingReminderId = id);
    try {
      final ok = await widget.api.dismissMaintenanceReminder(id);
      if (!mounted) return;
      if (ok) {
        setState(() =>
            _reminders.removeWhere((item) => item['id'].toString() == id));
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Reminder skipped.')));
      } else {
        setState(
            () => _reminderError = 'Could not skip the reminder. Try syncing.');
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _reminderError = 'Could not skip the reminder while offline.');
      }
    } finally {
      if (mounted) setState(() => _completingReminderId = null);
    }
  }

  Future<void> _addReminder() async {
    if (!widget.access.canLogMaintenance) return;
    final id = widget.vehicleId;
    final isRemote = id != null &&
        RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(id);
    if (!isRemote) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Sync this vehicle with your account before adding reminders.')));
      return;
    }
    final type = TextEditingController(text: 'Oil Change');
    final dueKm = TextEditingController();
    final repeatKm = TextEditingController();
    final repeatMonths = TextEditingController();
    final remindKm = TextEditingController();
    final remindDays = TextEditingController();
    final reminderNotes = TextEditingController();
    DateTime? dueDate;
    String? error;
    var saving = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ControllerOwner(
        controllers: [type, dueKm, repeatKm, repeatMonths],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Add service reminder'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ServiceTypeField(controller: type, label: 'Service'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: dueKm,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText:
                              'Due at odometer (${Units.current.distanceUnit})',
                          hintText: 'e.g. 50000'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            dueDate == null
                                ? 'No due date'
                                : 'Due ${dueDate!.toIso8601String().substring(0, 10)}',
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate:
                                  dueDate ?? now.add(const Duration(days: 30)),
                              firstDate: now,
                              lastDate: now.add(const Duration(days: 3650)),
                            );
                            if (picked != null) {
                              setDialogState(() => dueDate = picked);
                            }
                          },
                          child: const Text('Pick date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: repeatKm,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText:
                              'Repeat every (${Units.current.distanceUnit}, optional)',
                          hintText: 'e.g. 5000'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: repeatMonths,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Repeat every (months, optional)',
                          hintText: 'e.g. 6'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: remindKm,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText:
                              'Remind me before (${Units.current.distanceUnit}, optional)',
                          hintText: '1000'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: remindDays,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Remind me before (days, optional)',
                          hintText: '7'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reminderNotes,
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                      decoration:
                          const InputDecoration(labelText: 'Notes (optional)'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'When you log this service, the next reminder is scheduled for you.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    saving ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        final name = type.text
                            .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
                            .trim();
                        final km = int.tryParse(dueKm.text.trim());
                        final rKm = int.tryParse(repeatKm.text.trim());
                        final rMonths = int.tryParse(repeatMonths.text.trim());
                        if (name.isEmpty) {
                          setDialogState(() => error = 'Enter the service.');
                          return;
                        }
                        if (km == null && dueDate == null) {
                          setDialogState(() => error =
                              'Set a due odometer reading, a due date, or both.');
                          return;
                        }
                        if ((dueKm.text.trim().isNotEmpty && km == null) ||
                            (repeatKm.text.trim().isNotEmpty && rKm == null) ||
                            (repeatMonths.text.trim().isNotEmpty &&
                                rMonths == null)) {
                          setDialogState(() => error = 'Use whole numbers.');
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          final result =
                              await widget.api.createMaintenanceReminder({
                            'vehicle': id,
                            'service_type': name,
                            if (km != null)
                              'due_odometer_km':
                                  Units.current.toKm(km.toDouble()).round(),
                            if (dueDate != null)
                              'due_date':
                                  dueDate!.toIso8601String().substring(0, 10),
                            if (rKm != null && rKm > 0)
                              'repeat_every_km':
                                  Units.current.toKm(rKm.toDouble()).round(),
                            if (rMonths != null && rMonths > 0)
                              'repeat_every_months': rMonths,
                            if (int.tryParse(remindKm.text.trim()) != null)
                              'remind_before_km': Units.current
                                  .toKm(int.parse(remindKm.text.trim())
                                      .toDouble())
                                  .round(),
                            if (int.tryParse(remindDays.text.trim()) != null)
                              'remind_before_days':
                                  int.parse(remindDays.text.trim()),
                            if (reminderNotes.text.trim().isNotEmpty)
                              'notes': reminderNotes.text.trim(),
                          });
                          if (result == null) {
                            setDialogState(() {
                              saving = false;
                              error =
                                  'Could not save the reminder. Check your connection.';
                            });
                            return;
                          }
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext, true);
                          }
                        } catch (_) {
                          setDialogState(() {
                            saving = false;
                            error =
                                'Reminders need a connection. Try again when online.';
                          });
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Reminder added.')));
      await _loadReminders();
      unawaited(widget.onSync?.call());
    }
  }

  Future<void> _add() => _openForm();

  Future<void> _delete(MaintenanceRecord record) async {
    if (!widget.access.can(Permission.maintenanceDelete)) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete service record?'),
        content: Text(
            '${record.serviceType} will be removed. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await widget.store.deleteRecord(record.id);
    widget.onChanged();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Service record deleted.')));
    final sync = widget.onSync;
    if (sync != null) {
      unawaited(sync().then((_) => _loadReminders(), onError: (_) {}));
    }
  }

  /// Log a new service, or edit [editing].
  Future<void> _openForm({MaintenanceRecord? editing}) async {
    if (editing == null && !widget.access.canLogMaintenance) return;
    if (editing != null && !widget.access.can(Permission.maintenanceEdit)) {
      return;
    }
    final serviceTypeController =
        TextEditingController(text: editing?.serviceType ?? '');
    final odometerController = TextEditingController(
        text: editing != null && editing.odometerKm > 0
            ? Units.current.distanceText(editing.odometerKm)
            : '');
    final costController = TextEditingController(
        text: editing == null
            ? ''
            : (editing.cost == editing.cost.roundToDouble()
                ? editing.cost.toStringAsFixed(0)
                : editing.cost.toStringAsFixed(2)));
    final notesController = TextEditingController(text: editing?.notes ?? '');
    final partsController =
        TextEditingController(text: editing?.partsReplaced.join(', ') ?? '');
    final technicianController =
        TextEditingController(text: editing?.technician ?? '');
    final centerController =
        TextEditingController(text: editing?.serviceCenter ?? '');
    String? vehicleId = editing != null
        ? editing.vehicleId
        : widget.vehicles.any((vehicle) => vehicle.id == widget.vehicleId)
            ? widget.vehicleId
            : widget.vehicles.isNotEmpty
                ? widget.vehicles.first.id
                : null;
    DateTime serviceDate = editing?.serviceDate ?? DateTime.now();

    String? serviceTypeError;
    String? odometerError;
    String? costError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (context) => ControllerOwner(
        controllers: [
          serviceTypeController,
          odometerController,
          costController,
          notesController,
        ],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(editing == null ? 'Log service' : 'Edit service'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.vehicles.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        value: vehicleId,
                        isExpanded: true,
                        items: widget.vehicles
                            .map((v) => DropdownMenuItem(
                                value: v.id, child: Text(v.label)))
                            .toList(),
                        onChanged: (v) => setDialogState(() => vehicleId = v),
                        decoration: const InputDecoration(
                          labelText: 'Vehicle',
                          prefixIcon: Icon(Icons.directions_car_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ServiceTypeField(
                      controller: serviceTypeController,
                      errorText: serviceTypeError,
                      onChanged: () {
                        if (serviceTypeError != null) {
                          setDialogState(() => serviceTypeError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: odometerController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Odometer',
                        suffixText: Units.current.distanceUnit,
                        prefixIcon: const Icon(Icons.speed_outlined),
                        errorText: odometerError,
                      ),
                      onChanged: (_) {
                        if (odometerError != null) {
                          setDialogState(() => odometerError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: costController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Total cost',
                        prefixIcon: const Icon(Icons.payments_outlined),
                        errorText: costError,
                      ),
                      onChanged: (_) {
                        if (costError != null) {
                          setDialogState(() => costError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: partsController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Parts replaced (optional)',
                        hintText: 'e.g. Oil filter, 5W-30 oil (comma separated)',
                        prefixIcon: Icon(Icons.build_circle_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: technicianController,
                      maxLength: 150,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Technician (optional)',
                        prefixIcon: Icon(Icons.engineering_outlined),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: centerController,
                      maxLength: 180,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Service center (optional)',
                        prefixIcon: Icon(Icons.store_mall_directory_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        // Validation and sanitization
                        final serviceType = serviceTypeController.text
                            .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
                            .trim();
                        final odoText = odometerController.text.trim();
                        final costText = costController.text.trim();
                        final notes = notesController.text
                            .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
                            .trim();

                        bool hasError = false;

                        if (serviceType.isEmpty) {
                          setDialogState(
                              () => serviceTypeError = 'Enter a service type.');
                          hasError = true;
                        }

                        int odo = 0;
                        if (odoText.isNotEmpty) {
                          final parsed = int.tryParse(odoText);
                          if (parsed == null || parsed < 0) {
                            setDialogState(() => odometerError =
                                'Enter a valid odometer reading.');
                            hasError = true;
                          } else if (parsed > 9999999) {
                            setDialogState(() =>
                                odometerError = 'Odometer seems too high.');
                            hasError = true;
                          } else {
                            odo = Units.current.toKm(parsed.toDouble()).round();
                          }
                        }

                        double cost = 0;
                        if (costText.isNotEmpty) {
                          final parsed = double.tryParse(costText);
                          if (parsed == null || parsed < 0) {
                            setDialogState(
                                () => costError = 'Enter a valid cost amount.');
                            hasError = true;
                          } else if (!parsed.isFinite || parsed > 99999999999) {
                            setDialogState(
                                () => costError = 'Cost is too large.');
                            hasError = true;
                          } else {
                            cost = parsed;
                          }
                        }

                        if (hasError) return;

                        final record = MaintenanceRecord(
                          id: editing?.id ?? LocalMaintenanceStore.newId(),
                          vehicleId: vehicleId ?? '',
                          serviceType: serviceType,
                          serviceDate: serviceDate,
                          odometerKm: odo,
                          cost: cost,
                          partsReplaced: partsController.text
                              .split(',')
                              .map((part) => part.trim())
                              .where((part) => part.isNotEmpty)
                              .toList(),
                          technician: technicianController.text.trim(),
                          serviceCenter: centerController.text.trim(),
                          notes: notes.length > 500
                              ? notes.substring(0, 500)
                              : notes,
                        );
                        setDialogState(() => saving = true);
                        try {
                          // Wait for the local save so the list is up to date when the dialog closes.
                          if (editing == null) {
                            await widget.store.addRecord(record);
                          } else {
                            await widget.store.updateRecord(record);
                          }
                        } catch (_) {
                          setDialogState(() => saving = false);
                          return;
                        }
                        widget.onChanged();
                        if (context.mounted) Navigator.pop(context);
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(editing == null
                                ? 'Service saved. Reminders update once it syncs.'
                                : 'Service updated.'),
                          ),
                        );
                        // A service can complete or roll forward a reminder on the server.
                        final sync = widget.onSync;
                        if (sync != null) {
                          unawaited(sync()
                              .then((_) => _loadReminders(), onError: (_) {}));
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reminderTypes = <String>{
      for (final r in _reminders) (r['service_type'] ?? 'Service').toString()
    }.toList()
      ..sort();
    final shown = _reminders.where((r) {
      final overdue =
          (r['computed_status'] ?? r['status']).toString() == 'overdue';
      final statusOk = _reminderStatus == 'all' ||
          (_reminderStatus == 'overdue' ? overdue : !overdue);
      final typeOk = _reminderType == 'all' ||
          (r['service_type'] ?? 'Service').toString() == _reminderType;
      return statusOk && typeOk;
    }).toList();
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

    final scheme = Theme.of(context).colorScheme;

    final onReminders = _tabs.index == 0;
    final fab = !widget.access.canLogMaintenance
        ? null
        : onReminders
            ? FloatingActionButton.extended(
                onPressed: _addReminder,
                icon: const Icon(Icons.add_alarm_outlined),
                label: const Text('Reminder'),
              )
            : FloatingActionButton.extended(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: const Text('Service'),
              );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: fab,
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: [
              Tab(
                icon: const Icon(Icons.notifications_active_outlined),
                text: _reminders.isEmpty
                    ? 'Reminders'
                    : 'Reminders (${_reminders.length})',
              ),
              const Tab(icon: Icon(Icons.history), text: 'Logs'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _reminderStatus,
                              decoration:
                                  const InputDecoration(labelText: 'Status'),
                              items: const [
                                DropdownMenuItem(
                                    value: 'all', child: Text('All')),
                                DropdownMenuItem(
                                    value: 'overdue', child: Text('Overdue')),
                                DropdownMenuItem(
                                    value: 'upcoming',
                                    child: Text('Upcoming')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _reminderStatus = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: reminderTypes.contains(_reminderType)
                                  ? _reminderType
                                  : 'all',
                              decoration: const InputDecoration(
                                  labelText: 'Service type'),
                              items: [
                                const DropdownMenuItem(
                                    value: 'all', child: Text('All types')),
                                for (final t in reminderTypes)
                                  DropdownMenuItem(
                                      value: t,
                                      child: Text(t,
                                          overflow: TextOverflow.ellipsis)),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _reminderType = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PullToRefresh(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 88),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
            // Upcoming reminders section
            _loadingReminders
                ? const SkeletonList(itemCount: 3, itemHeight: 72)
                : _reminderError != null
                    ? AppCard(
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off_outlined,
                                color: scheme.onSurfaceVariant),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _reminderError!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      )
                    : shown.isEmpty && _reminders.isNotEmpty
                        ? const EmptyState(
                            icon: Icons.filter_alt_off_outlined,
                            title: 'No matching reminders',
                            message: 'Try a different status or service type.',
                          )
                    : _reminders.isEmpty
                        ? const EmptyState(
                            icon: Icons.event_available_outlined,
                            title: 'No open reminders',
                            message:
                                'All scheduled service intervals are on track.',
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: shown.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final reminder = shown[index];
                              final isOverdue = (reminder['computed_status'] ??
                                      reminder['status']) ==
                                  'overdue';
                              return AppCard(
                                padding: EdgeInsets.zero,
                                child: ListTile(
                                  onTap: () {
                                    String? n(String k) =>
                                        reminder[k] == null ? null : '${reminder[k]}';
                                    String? km(String k) => reminder[k] == null
                                        ? null
                                        : Units.current.distance(
                                            int.tryParse('${reminder[k]}') ?? 0);
                                    showDetailsSheet(
                                      context,
                                      title: (reminder['service_type'] ??
                                              'Service reminder')
                                          .toString(),
                                      subtitle: (reminder['computed_status'] ??
                                              reminder['status'] ??
                                              'open')
                                          .toString()
                                          .replaceAll('_', ' '),
                                      rows: [
                                        ('Service', n('service_type')),
                                        (
                                          'Status',
                                          (reminder['computed_status'] ??
                                                  reminder['status'])
                                              ?.toString()
                                              .replaceAll('_', ' ')
                                        ),
                                        ('Due at odometer', km('due_odometer_km')),
                                        ('Due date', n('due_date')),
                                        ('Days remaining', n('days_remaining')),
                                        ('Repeats every km', km('repeat_every_km')),
                                        (
                                          'Repeats every months',
                                          n('repeat_every_months')
                                        ),
                                        ('Remind before', km('remind_before_km')),
                                        (
                                          'Remind before days',
                                          n('remind_before_days')
                                        ),
                                        ('Notes', n('notes')),
                                        ('Completed', n('completed_at')),
                                      ],
                                      actions: [
                                        if (widget.access
                                            .can(Permission.maintenanceEdit)) ...[
                                          DetailsAction('Mark done',
                                              () => _completeReminder(reminder)),
                                          DetailsAction('Skip',
                                              () => _dismissReminder(reminder)),
                                        ],
                                        if (widget.access
                                            .can(Permission.maintenanceDelete))
                                          DetailsAction('Delete',
                                              () => _deleteReminder(reminder),
                                              danger: true),
                                      ],
                                    );
                                  },
                                  leading: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: (isOverdue
                                              ? AppColors.danger
                                              : scheme.primary)
                                          .withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      isOverdue
                                          ? Icons.warning_amber_rounded
                                          : Icons.event_note_outlined,
                                      color: isOverdue
                                          ? AppColors.danger
                                          : scheme.primary,
                                    ),
                                  ),
                                  title: Text(
                                      (reminder['service_type'] ?? 'Service')
                                          .toString()),
                                  subtitle: Text(reminderSummary(reminder)),
                                  trailing: widget.access
                                          .can(Permission.maintenanceEdit)
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Skip this reminder',
                                              onPressed:
                                                  _completingReminderId ==
                                                          reminder['id']
                                                              .toString()
                                                      ? null
                                                      : () => _dismissReminder(
                                                          reminder),
                                              icon: const Icon(Icons
                                                  .notifications_off_outlined),
                                            ),
                                            if (widget.access.can(
                                                Permission.maintenanceDelete))
                                              IconButton(
                                                tooltip: 'Delete reminder',
                                                onPressed:
                                                    _completingReminderId ==
                                                            reminder['id']
                                                                .toString()
                                                        ? null
                                                        : () => _deleteReminder(
                                                            reminder),
                                                icon: const Icon(
                                                    Icons.delete_outline),
                                              ),
                                            IconButton(
                                              tooltip: 'Mark done',
                                              onPressed:
                                                  _completingReminderId ==
                                                          reminder['id']
                                                              .toString()
                                                      ? null
                                                      : () => _completeReminder(
                                                          reminder),
                                              icon: _completingReminderId ==
                                                      reminder['id'].toString()
                                                  ? const SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child:
                                                          CircularProgressIndicator(
                                                              strokeWidth: 2),
                                                    )
                                                  : const Icon(Icons
                                                      .check_circle_outline),
                                            ),
                                          ],
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),

                    ],
                  ),
                ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: widget.vehicles
                            .any((vehicle) => vehicle.id == _vehicleFilterId)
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
                            child: Text(vehicle.label,
                                overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _vehicleFilterId = value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _periodFilter,
                    decoration: const InputDecoration(labelText: 'Period'),
                    items: const [
                      DropdownMenuItem(value: '7', child: Text('Last 7 days')),
                      DropdownMenuItem(
                          value: '30', child: Text('Last 30 days')),
                      DropdownMenuItem(
                          value: '60', child: Text('Last 60 days')),
                      DropdownMenuItem(value: 'all', child: Text('All time')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _periodFilter = value);
                    },
                  ),
                ),
              ],
            ),
                    ),
                    Expanded(
                      child: PullToRefresh(
                        onRefresh: _refresh,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 88),
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
            // Service history list with empty state
            records.isEmpty
                ? EmptyListState(
                    icon: Icons.build_outlined,
                    title: cutoff == null && _vehicleFilterId == _allVehicles
                        ? 'No service records yet'
                        : 'No matching records',
                    message: cutoff == null && _vehicleFilterId == _allVehicles
                        ? 'Log your first service to start building history.'
                        : 'Try adjusting the filters to find records.',
                    onRefresh: _refresh,
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final record = records[index];
                      return _buildRecordCard(context, record);
                    },
                  ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    await widget.api.listMaintenanceReminders(vehicle: widget.vehicleId);
    widget.onChanged();
  }

  Widget _buildRecordCard(BuildContext context, MaintenanceRecord record) {
    final scheme = Theme.of(context).colorScheme;
    final canEdit = widget.access.can(Permission.maintenanceEdit);
    final canDelete = widget.access.can(Permission.maintenanceDelete);
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: () => showDetailsSheet(
          context,
          title: record.serviceType,
          subtitle:
              '${record.serviceDate.toLocal().toString().split(' ').first} • ${record.cost.toStringAsFixed(2)}',
          rows: [
            ('Service', record.serviceType),
            ('Date', record.serviceDate.toLocal().toString().split(' ').first),
            ('Odometer', Units.current.distance(record.odometerKm)),
            ('Cost', record.cost.toStringAsFixed(2)),
            ('Parts replaced', record.partsReplaced.join(', ')),
            ('Technician', record.technician),
            ('Service center', record.serviceCenter),
            ('Notes', record.notes),
          ],
          actions: [
            if (canEdit)
              DetailsAction('Edit', () => _openForm(editing: record)),
            if (canDelete)
              DetailsAction('Delete', () => _delete(record), danger: true),
          ],
        ),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: scheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.build_rounded, color: scheme.primary),
        ),
        title: Text(record.serviceType),
        subtitle: Text(
          '${record.serviceDate.toLocal().toString().split(' ').first} • '
          '${Units.current.distance(record.odometerKm)} • ${record.cost.toStringAsFixed(2)}'
          '${record.partsReplaced.isNotEmpty ? '\n${record.partsReplaced.join(', ')}' : ''}'
          '${(record.serviceCenter.isNotEmpty || record.technician.isNotEmpty) ? '\n${[record.serviceCenter, record.technician].where((v) => v.isNotEmpty).join(' • ')}' : ''}'
          '${record.notes.isNotEmpty ? '\n${record.notes}' : ''}',
        ),
        isThreeLine: record.notes.isNotEmpty ||
            record.partsReplaced.isNotEmpty ||
            record.serviceCenter.isNotEmpty ||
            record.technician.isNotEmpty,
        trailing: (canEdit || canDelete)
            ? PopupMenuButton<String>(
                tooltip: 'Edit or delete',
                onSelected: (value) {
                  if (value == 'edit') _openForm(editing: record);
                  if (value == 'delete') _delete(record);
                },
                itemBuilder: (context) => [
                  if (canEdit)
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (canDelete)
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              )
            : null,
      ),
    );
  }
}
