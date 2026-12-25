import 'package:flutter/material.dart';

import '../features/analytics/analytics_engine.dart';
import '../models/fuel_record.dart';
import '../models/maintenance_record.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import '../services/units.dart';

/// Expense & usage summary with filters (dates, vehicles, fuel type), grouping and sorting.
/// Computed on the phone from the local data, so it works offline.
class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({
    super.key,
    required this.fuel,
    required this.services,
    required this.trips,
    required this.vehicles,
    required this.currency,
  });

  final List<FuelRecord> fuel;
  final List<MaintenanceRecord> services;
  final List<Trip> trips;
  final List<Vehicle> vehicles;
  final String currency;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

const _groupLabels = {
  AnalyticsGroup.day: 'Day',
  AnalyticsGroup.week: 'Week',
  AnalyticsGroup.month: 'Month',
  AnalyticsGroup.year: 'Year',
  AnalyticsGroup.vehicle: 'Vehicle',
  AnalyticsGroup.fuelType: 'Fuel type',
  AnalyticsGroup.serviceType: 'Service',
};

const _sortLabels = {
  AnalyticsSort.label: 'Name / date',
  AnalyticsSort.totalExpense: 'Total spend',
  AnalyticsSort.fuelCost: 'Fuel spend',
  AnalyticsSort.maintenanceCost: 'Service spend',
  AnalyticsSort.fuelLitres: 'Fuel bought',
  AnalyticsSort.tripCount: 'Trips',
  AnalyticsSort.distanceKm: 'Distance',
  AnalyticsSort.duration: 'Travel time',
  AnalyticsSort.avgSpeed: 'Average speed',
  AnalyticsSort.costPerKm: 'Cost per distance',
};

class _AnalyticsPageState extends State<AnalyticsPage> {
  late AnalyticsFilter _filter = AnalyticsFilter(
    from: DateTime.now().subtract(const Duration(days: 29)),
    to: DateTime.now(),
  );
  String _preset = '30';

  String _money(double v) {
    final s = v.round().toString();
    final grouped = s.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return '${widget.currency} $grouped';
  }

  String _duration(double seconds) {
    if (seconds <= 0) return '—';
    final h = seconds ~/ 3600;
    final m = ((seconds % 3600) / 60).round();
    return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${m}m';
  }

  void _preset_(String id) {
    final now = DateTime.now();
    setState(() {
      _preset = id;
      _filter = switch (id) {
        '7' => _filter.copyWith(from: now.subtract(const Duration(days: 6)), to: now),
        '30' => _filter.copyWith(from: now.subtract(const Duration(days: 29)), to: now),
        '90' => _filter.copyWith(from: now.subtract(const Duration(days: 89)), to: now),
        'month' => _filter.copyWith(from: DateTime(now.year, now.month, 1), to: now),
        'year' => _filter.copyWith(from: DateTime(now.year, 1, 1), to: now),
        _ => _filter.copyWith(clearDates: true),
      };
    });
  }

  Future<void> _pickDate(bool isFrom) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _filter.from : _filter.to) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      _preset = '';
      _filter = isFrom
          ? _filter.copyWith(from: picked, to: _filter.to ?? now)
          : _filter.copyWith(to: picked, from: _filter.from ?? DateTime(2000));
    });
  }

  String _date(DateTime? d) => d == null
      ? 'Any'
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = buildReport(
      fuel: widget.fuel,
      services: widget.services,
      trips: widget.trips,
      vehicles: widget.vehicles,
      filter: _filter,
    );
    final t = report.totals;
    final fuelTypes = {
      for (final v in widget.vehicles) v.fuelType.toLowerCase(),
    }.toList()
      ..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text('Analytics', style: theme.textTheme.headlineSmall),
        Text('Expense and usage summary',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        // Period presets
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (id, label) in const [
            ('7', '7 days'),
            ('30', '30 days'),
            ('90', '90 days'),
            ('month', 'This month'),
            ('year', 'This year'),
            ('all', 'All time'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _preset == id,
              onSelected: (_) => _preset_(id),
            ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickDate(true),
              icon: const Icon(Icons.event, size: 18),
              label: Text('From ${_date(_filter.from)}'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickDate(false),
              icon: const Icon(Icons.event, size: 18),
              label: Text('To ${_date(_filter.to)}'),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (widget.vehicles.length > 1)
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(
              label: const Text('All vehicles'),
              selected: _filter.vehicleIds.isEmpty,
              onSelected: (_) =>
                  setState(() => _filter = _filter.copyWith(vehicleIds: {})),
            ),
            for (final v in widget.vehicles)
              FilterChip(
                label: Text(v.label),
                selected: _filter.vehicleIds.contains(v.id),
                onSelected: (on) => setState(() {
                  final next = {..._filter.vehicleIds};
                  on ? next.add(v.id) : next.remove(v.id);
                  _filter = _filter.copyWith(vehicleIds: next);
                }),
              ),
          ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String?>(
              value: _filter.fuelType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Fuel type'),
              items: [
                const DropdownMenuItem(value: null, child: Text('All')),
                for (final f in fuelTypes)
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) => setState(() => _filter =
                  _filter.copyWith(fuelType: v, clearFuelType: v == null)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<AnalyticsGroup>(
              value: _filter.group,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Group by'),
              items: [
                for (final e in _groupLabels.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _filter = _filter.copyWith(
                  group: v, sort: AnalyticsSort.label, descending: false)),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<AnalyticsSort>(
              value: _filter.sort,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sort by'),
              items: [
                for (final e in _sortLabels.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _filter = _filter.copyWith(
                  sort: v,
                  descending: v != AnalyticsSort.label)),
            ),
          ),
          IconButton(
            tooltip: _filter.descending ? 'Highest first' : 'Lowest first',
            onPressed: () => setState(() =>
                _filter = _filter.copyWith(descending: !_filter.descending)),
            icon: Icon(_filter.descending
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded),
          ),
        ]),
        const SizedBox(height: 16),
        _kpiGrid(theme, [
          ('Total expense', _money(t.totalExpense),
              t.costPerKm == null ? null : '${_money(t.costPerKm! / Units.current.distanceValue(1))} per ${Units.current.distanceUnit}'),
          ('Fuel spend', _money(t.fuelCost),
              '${t.fillUps} fill-ups · ${Units.current.volume(t.fuelLitres)}'),
          ('Service spend', _money(t.maintenanceCost),
              '${t.serviceCount} services'),
          ('Trips', '${t.tripCount}',
              t.avgTripKm == null ? null : 'avg ${Units.current.distance(t.avgTripKm!, digits: 1)}'),
          ('Distance', Units.current.distance(t.distanceKm, digits: 1),
              t.longestTripKm > 0 ? 'longest ${Units.current.distance(t.longestTripKm, digits: 1)}' : null),
          ('Travel time', _duration(t.durationSeconds),
              t.avgTripSeconds == null ? null : 'avg ${_duration(t.avgTripSeconds!)} / trip'),
          ('Avg speed', t.avgSpeedKmh == null ? '—' : Units.current.speed(t.avgSpeedKmh!), null),
          ('Avg fuel price', t.avgFuelPrice == null ? '—' : '${_money(Units.current.pricePerVolumeValue(t.avgFuelPrice!))}${Units.current.pricePerVolumeUnit}', null),
          ('Consumption', t.consumptionL100 == null ? '—' : Units.current.consumption(t.consumptionL100!), 'from trips with fuel'),
        ]),
        const SizedBox(height: 20),
        Text('By ${_groupLabels[_filter.group]!.toLowerCase()}',
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (report.groups.isEmpty)
          const Text('Nothing recorded for these filters.')
        else
          for (final g in report.groups)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text(g.label,
                            style: theme.textTheme.titleSmall)),
                    Text(_money(g.totalExpense),
                        style: theme.textTheme.titleSmall),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    'Fuel ${_money(g.fuelCost)} · Service ${_money(g.maintenanceCost)}\n'
                    '${g.tripCount} trips · ${Units.current.distance(g.distanceKm, digits: 1)} · ${_duration(g.durationSeconds)}'
                    '${g.avgSpeedKmh == null ? '' : ' · ${Units.current.speed(g.avgSpeedKmh!)} avg'}',
                    style: theme.textTheme.bodySmall,
                  ),
                ]),
              ),
            ),
        const SizedBox(height: 12),
        _breakdown(theme, 'Fuel spend by fuel type', report.fuelByType,
            (b) => b.fuelCost),
        _breakdown(theme, 'Service spend by service', report.serviceByType,
            (b) => b.maintenanceCost),
      ],
    );
  }

  Widget _kpiGrid(ThemeData theme, List<(String, String, String?)> items) {
    return LayoutBuilder(builder: (context, c) {
      final width = (c.maxWidth - 8) / 2;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (label, value, note) in items)
          SizedBox(
            width: width,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label.toUpperCase(),
                      style: theme.textTheme.labelSmall),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value, style: theme.textTheme.titleLarge),
                  ),
                  if (note != null)
                    Text(note, style: theme.textTheme.bodySmall),
                ]),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _breakdown(ThemeData theme, String title, List<AnalyticsBucket> rows,
      double Function(AnalyticsBucket) value) {
    final shown = rows.where((r) => value(r) > 0).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final max = shown.map(value).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final r in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(r.label)),
                Text(_money(value(r))),
              ]),
              const SizedBox(height: 2),
              LinearProgressIndicator(value: value(r) / max, minHeight: 6),
            ]),
          ),
      ]),
    );
  }
}
