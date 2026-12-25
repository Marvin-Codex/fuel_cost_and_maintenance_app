import 'package:flutter/material.dart';

import '../features/trips/odometer_trip.dart';
import '../services/units.dart';
import 'form_fields.dart';
import '../services/local_trip_store.dart';
import '../services/local_vehicle_store.dart';

/// Record a trip without GPS: note the odometer when you leave, and again when you arrive.
/// Works offline; the trip is queued for sync like any other.
class OdometerTripCard extends StatefulWidget {
  const OdometerTripCard({
    super.key,
    required this.store,
    required this.vehicleId,
    required this.vehicleLabel,
    required this.enabled,
    required this.onChanged,
    this.vehicleStore,
  });

  final LocalTripStore store;
  final String vehicleId;
  final String vehicleLabel;

  /// False while a GPS trip is being recorded, so the two cannot overlap.
  final bool enabled;
  final VoidCallback onChanged;

  /// When given, readings keep the vehicle's tracked odometer up to date.
  final LocalVehicleStore? vehicleStore;

  @override
  State<OdometerTripCard> createState() => _OdometerTripCardState();
}

class _OdometerTripCardState extends State<OdometerTripCard> {
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  OdometerTripDraft? _draft;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _done;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OdometerTripCard old) {
    super.didUpdateWidget(old);
    if (old.vehicleId != widget.vehicleId) {
      _error = null;
      _done = null;
      _load();
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final draft = await widget.store.activeOdometerTrip(widget.vehicleId);
    if (!mounted) return;
    final tracked = (await widget.vehicleStore?.odometerFor(widget.vehicleId))?.km;
    final last = tracked ?? widget.store.lastKnownOdometer(widget.vehicleId);
    setState(() {
      _draft = draft;
      _loading = false;
      if (draft == null && _start.text.isEmpty && last != null) {
        _start.text = Units.current.distanceText(last);
      }
    });
  }

  Future<void> _begin() async {
    final problem = validateStartOdometer(Units.current.kmText(_start.text));
    final from = _from.text.trim();
    if (from.isEmpty) {
      setState(() => _error = 'Enter where you are starting from.');
      return;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      await widget.store.startOdometerTrip(OdometerTripDraft(
        vehicleId: widget.vehicleId,
        startLocation: from,
        destination: _to.text.trim().isEmpty ? 'Not set' : _to.text.trim(),
        startedAt: DateTime.now(),
        startOdometerKm: int.parse(Units.current.kmText(_start.text)),
      ));
      // The reading travels inside the trip, so it is not queued on its own.
      await widget.vehicleStore
          ?.recordReading(widget.vehicleId, int.parse(_start.text.trim()), queue: false);
      _from.clear();
      _to.clear();
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not start the trip. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    final draft = _draft!;
    final problem = validateEndOdometer(draft, Units.current.kmText(_end.text));
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final trip = await widget.store
          .finishOdometerTripFor(draft, int.parse(Units.current.kmText(_end.text)));
      await widget.vehicleStore
          ?.recordReading(widget.vehicleId, trip.endOdometerKm!, queue: false);
      _end.clear();
      _start.text = Units.current.distanceText(trip.endOdometerKm!);
      widget.onChanged();
      if (mounted) {
        setState(() => _done =
            'Trip saved: ${Units.current.distance(trip.distanceKm)} (${Units.current.distanceText(trip.startOdometerKm!)} → ${Units.current.distanceText(trip.endOdometerKm!)}).');
      }
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save the trip. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    await widget.store.discardOdometerTrip(widget.vehicleId);
    await _load();
  }

  String _when(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    final draft = _draft;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(draft == null ? 'Trip without GPS' : 'Odometer trip in progress',
                style: Theme.of(context).textTheme.titleMedium),
            Text(widget.vehicleLabel, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            if (draft == null) ...[
              _RouteFields(
                from: _from,
                to: _to,
                enabled: widget.enabled && !_busy,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _start,
                decoration: fieldDecoration(context, 'Odometer now',
                    icon: Icons.speed_outlined,
                    suffix: Units.current.distanceUnit,
                    helper: 'Prefilled with the tracked reading. Correct it from the dashboard.'),
                keyboardType: TextInputType.number,
                enabled: widget.enabled && !_busy,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.enabled && !_busy ? _begin : null,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start trip'),
                ),
              ),
              if (!widget.enabled)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Finish the GPS trip first.',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ] else ...[
              Row(children: [
                Icon(Icons.trip_origin, size: 16, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(draft.startLocation)),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 7),
                child: Container(width: 2, height: 12, color: scheme.outlineVariant),
              ),
              Row(children: [
                Icon(Icons.place, size: 16, color: scheme.error),
                const SizedBox(width: 8),
                Expanded(child: Text(draft.destination)),
              ]),
              const SizedBox(height: 6),
              Text('Started ${_when(draft.startedAt)} at ${Units.current.distance(draft.startOdometerKm)}',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              TextField(
                controller: _end,
                decoration: fieldDecoration(context, 'Odometer at the end',
                    icon: Icons.flag_outlined, suffix: Units.current.distanceUnit),
                keyboardType: TextInputType.number,
                enabled: !_busy,
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _finish,
                    icon: const Icon(Icons.flag),
                    label: const Text('Finish trip'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy ? null : _cancel,
                  child: const Text('Discard'),
                ),
              ]),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: scheme.error)),
              ),
            if (_done != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_done!),
              ),
          ],
        ),
      ),
    );
  }
}

/// From / to as one connected block: a dot, a dotted line and a pin.
class _RouteFields extends StatelessWidget {
  const _RouteFields({required this.from, required this.to, required this.enabled});

  final TextEditingController from;
  final TextEditingController to;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TextField(
        controller: from,
        enabled: enabled,
        textCapitalization: TextCapitalization.words,
        decoration: fieldDecoration(context, 'Starting from', icon: Icons.trip_origin),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: to,
        enabled: enabled,
        textCapitalization: TextCapitalization.words,
        decoration: fieldDecoration(context, 'Destination (optional)', icon: Icons.place_outlined),
      ),
    ]);
  }
}
