import 'package:flutter/material.dart';

import '../models/fuel_record.dart';
import '../services/local_fuel_store.dart';
import '../services/trip_fuel_links.dart';
import '../services/units.dart';

/// Offers to log a refill (or, before a trip, attach one already logged) so the system can work
/// out fuel used, tank level and trip cost. Returns the id of the refill linked, or null.
Future<String?> showTripRefillDialog(
  BuildContext context, {
  required bool beforeTrip,
  required String vehicleId,
  required String vehicleLabel,
  required LocalFuelStore fuelStore,
  required TripFuelLinks links,
  required String tripClientId,
  required double pricePerLitre,
  required Future<void> Function(bool ask) setAsk,
}) async {
  final linked = await links.all();
  final cutoff = DateTime.now().subtract(const Duration(days: 3));
  final existing = beforeTrip
      ? (await fuelStore.recordsAsync)
          .where((r) =>
              r.vehicleId == vehicleId &&
              !linked.containsKey(r.id) &&
              (r.filledAt ?? DateTime.now()).isAfter(cutoff))
          .take(6)
          .toList()
      : <FuelRecord>[];
  if (!context.mounted) return null;
  final id = await showDialog<String>(
    context: context,
    builder: (_) => _TripRefillDialog(
      beforeTrip: beforeTrip,
      vehicleLabel: vehicleLabel,
      vehicleId: vehicleId,
      fuelStore: fuelStore,
      existing: existing,
      pricePerLitre: pricePerLitre,
      setAsk: setAsk,
    ),
  );
  if (id == null || id.isEmpty) return null;
  await links.link(id, tripClientId);
  return id;
}

class _TripRefillDialog extends StatefulWidget {
  const _TripRefillDialog({
    required this.beforeTrip,
    required this.vehicleLabel,
    required this.vehicleId,
    required this.fuelStore,
    required this.existing,
    required this.pricePerLitre,
    required this.setAsk,
  });

  final bool beforeTrip;
  final String vehicleLabel;
  final String vehicleId;
  final LocalFuelStore fuelStore;
  final List<FuelRecord> existing;
  final double pricePerLitre;
  final Future<void> Function(bool ask) setAsk;

  @override
  State<_TripRefillDialog> createState() => _TripRefillDialogState();
}

class _TripRefillDialogState extends State<_TripRefillDialog> {
  late final TextEditingController _litres = TextEditingController();
  late final TextEditingController _price = TextEditingController(
      text: widget.pricePerLitre > 0
          ? Units.current
              .pricePerVolumeValue(widget.pricePerLitre)
              .toStringAsFixed(0)
          : '');
  final TextEditingController _odo = TextEditingController();
  bool _dontAsk = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _litres.dispose();
    _price.dispose();
    _odo.dispose();
    super.dispose();
  }

  double? get _total {
    final l = double.tryParse(_litres.text);
    final p = double.tryParse(_price.text);
    if (l == null || p == null || l <= 0 || p <= 0) return null;
    return l * p;
  }

  Future<void> _skip() async {
    if (_dontAsk) await widget.setAsk(false);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    final shownLitres = double.tryParse(_litres.text);
    final total = _total;
    if (shownLitres == null || shownLitres <= 0) {
      setState(() => _error = 'Enter how much fuel you added.');
      return;
    }
    if (total == null) {
      setState(() => _error = 'Enter the price you paid.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final odo = double.tryParse(_odo.text);
    final record = await widget.fuelStore.addRecord(
      vehicleId: widget.vehicleId,
      litres: Units.current.toLitres(shownLitres),
      // total = shown litres × shown price, whatever the unit system
      cost: total,
      odometer: odo == null ? null : Units.current.toKm(odo),
    );
    if (!mounted) return;
    if (record == null) {
      setState(() {
        _busy = false;
        _error = 'Those figures could not be saved.';
      });
      return;
    }
    Navigator.pop(context, record.id);
  }

  @override
  Widget build(BuildContext context) {
    final u = Units.current;
    final total = _total;
    return AlertDialog(
      title: Text(widget.beforeTrip ? 'Before you set off' : 'Log fuel for this trip'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.beforeTrip
                ? 'Did you refuel ${widget.vehicleLabel}? It helps us work out the fuel this trip uses, your tank level and the trip cost.'
                : 'Added fuel on the way? Log it so the trip stays accurate.'),
            const SizedBox(height: 12),
            TextField(
              controller: _litres,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Fuel added (${u.volumeUnit})'),
              onChanged: (_) => setState(() => _error = null),
            ),
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Price paid (per ${u.volumeUnit})'),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (total != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Total: ${total.toStringAsFixed(0)}'),
              ),
            TextField(
              controller: _odo,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Odometer (optional, ${u.distanceUnit})'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (widget.existing.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Or attach a refill you already logged',
                  style: Theme.of(context).textTheme.labelLarge),
              for (final r in widget.existing)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${u.volume(r.litres)} · ${r.cost.toStringAsFixed(0)}'),
                  subtitle: Text('${r.filledAt?.toLocal() ?? ''}'.split('.').first),
                  trailing: const Icon(Icons.attach_file),
                  onTap: _busy ? null : () => Navigator.pop(context, r.id),
                ),
            ],
            if (widget.beforeTrip)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text("Don't ask me again"),
                value: _dontAsk,
                onChanged: (v) => setState(() => _dontAsk = v ?? false),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : _skip,
            child: Text(widget.beforeTrip ? 'Skip' : 'Cancel')),
        FilledButton(
            onPressed: _busy ? null : _save, child: const Text('Save refill')),
      ],
    );
  }
}
