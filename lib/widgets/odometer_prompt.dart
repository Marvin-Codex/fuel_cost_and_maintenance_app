import 'package:flutter/material.dart';

import '../features/vehicles/odometer_tracking.dart';
import '../services/units.dart';
import 'form_fields.dart';
import '../services/local_vehicle_store.dart';

enum OdometerMoment { start, end }

/// A friendly, optional question around a trip. Returns the reading the person entered and
/// recorded, or null if they skipped (or the prompt is switched off). Never blocks a trip.
Future<int?> askOdometer(
  BuildContext context, {
  required LocalVehicleStore store,
  required String vehicleId,
  required String vehicleLabel,
  required OdometerMoment moment,
  bool queue = true,
}) async {
  if (!await store.askForOdometer) return null;
  final state = await store.odometerFor(vehicleId);
  if (!context.mounted) return null;
  final reading = await showDialog<int>(
    context: context,
    builder: (_) => _OdometerPromptDialog(
      store: store,
      state: state,
      vehicleLabel: vehicleLabel,
      moment: moment,
    ),
  );
  if (reading == null) return null;
  final next = await store.recordReading(vehicleId, reading, queue: queue);
  return next == null ? null : reading;
}

class _OdometerPromptDialog extends StatefulWidget {
  const _OdometerPromptDialog({
    required this.store,
    required this.state,
    required this.vehicleLabel,
    required this.moment,
  });

  final LocalVehicleStore store;
  final OdometerState? state;
  final String vehicleLabel;
  final OdometerMoment moment;

  @override
  State<_OdometerPromptDialog> createState() => _OdometerPromptDialogState();
}

class _OdometerPromptDialogState extends State<_OdometerPromptDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _dontAsk = false;

  @override
  void initState() {
    super.initState();
    // Start from what the system tracks, so most people only have to confirm it.
    final tracked = widget.state?.km;
    _controller = TextEditingController(
        text: tracked == null ? '' : Units.current.distanceText(tracked));
    _controller.selection =
        TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _close(int? value) async {
    if (_dontAsk) await widget.store.setAskForOdometer(false);
    if (mounted) Navigator.of(context).pop(value);
  }

  void _save() {
    final problem = validateReading(widget.state, Units.current.kmText(_controller.text));
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    _close(int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final start = widget.moment == OdometerMoment.start;
    return AlertDialog(
      title: Text(start ? 'Quick odometer check?' : 'Odometer after this trip?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Entering what your dashboard shows is optional. It helps recalibrate the distance '
              'we track, so oil change and service reminders are timed correctly.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (s != null) ...[
              const SizedBox(height: 8),
              Text(
                '${widget.vehicleLabel}: tracked ${Units.current.distance(s.km)}${s.isEstimated ? ' (estimated)' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: fieldDecoration(context, 'Odometer',
                  icon: Icons.speed_outlined,
                  suffix: Units.current.distanceUnit,
                  error: _error),
              onSubmitted: (_) => _save(),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _dontAsk,
              onChanged: (v) => setState(() => _dontAsk = v ?? false),
              title: const Text("Don't ask me again"),
              subtitle: const Text('You can turn this back on in Settings.'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => _close(null), child: const Text('Skip')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
