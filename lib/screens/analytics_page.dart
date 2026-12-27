import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../features/analytics/analytics_engine.dart';
import '../features/analytics/analytics_export.dart';
import '../features/analytics/cost_engine.dart';
import '../features/analytics/fuel_anomalies.dart';
import '../models/fuel_record.dart';
import '../models/maintenance_record.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import '../services/api_service.dart';
import '../services/units.dart';
import '../widgets/upgrade_prompt.dart';
import '../widgets/cost_dashboard.dart';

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
    this.api,
    this.canExport = false,
    this.canCosts = true,
    this.canFuelAlerts = true,
  });

  final List<FuelRecord> fuel;
  final List<MaintenanceRecord> services;
  final List<Trip> trips;
  final List<Vehicle> vehicles;
  final String currency;
  /// Signed-in API (null offline/local): adds the driving-behaviour figures from the server.
  final ApiService? api;
  final bool canExport;

  /// Package gates (`costs.view`, `fuel.alerts`); locked features show an upgrade banner.
  final bool canCosts;
  final bool canFuelAlerts;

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
  Behaviour? _behaviour;
  String _behaviourKey = '';
  int _behaviourRequest = 0;
  bool _exporting = false;
  int _view = 0; // 0 summary, 1 vehicle costs

  Map<String, String> _serverQuery() => {
        'group_by': 'month',
        if (_filter.from != null) 'from': _date(_filter.from),
        if (_filter.to != null) 'to': _date(_filter.to),
        if (_filter.vehicleIds.isNotEmpty) 'vehicle': _filter.vehicleIds.join(','),
        if (_filter.fuelType != null) 'fuel_type': _filter.fuelType!,
      };

  /// Driving-behaviour totals (overspeed, hard braking, idling, top speed) are only kept on the
  /// server, so they appear when it can be reached and follow the same filters.
  Future<void> _loadBehaviour() async {
    final api = widget.api;
    if (api == null) return;
    final query = _serverQuery();
    final key = query.toString();
    if (key == _behaviourKey) return;
    _behaviourKey = key;
    final request = ++_behaviourRequest;
    final data = await api.fetchAnalyticsReport(query);
    if (!mounted || request != _behaviourRequest) return;
    final totals = data?['totals'];
    setState(() => _behaviour =
        totals is Map<String, dynamic> ? Behaviour.fromJson(totals) : null);
  }

  String get _scopeText => _filter.vehicleIds.isEmpty
      ? 'all vehicles'
      : widget.vehicles
          .where((v) => _filter.vehicleIds.contains(v.id))
          .map((v) => v.label)
          .join(', ');

  String get _periodText => '${_filter.from == null ? 'start' : _date(_filter.from)}'
      ' to ${_filter.to == null ? 'today' : _date(_filter.to)}';

  Future<void> _export(bool pdf, AnalyticsReport report) async {
    setState(() => _exporting = true);
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final file = File('${dir.path}/analytics-$stamp.${pdf ? 'pdf' : 'csv'}');
      if (pdf) {
        await file.writeAsBytes(await buildPdf(report, _filter, widget.currency,
            behaviour: _behaviour,
            periodText: _periodText,
            scopeText: _scopeText));
      } else {
        await file.writeAsString(
            buildCsv(report, widget.currency, behaviour: _behaviour));
      }
      await Share.shareXFiles([XFile(file.path)],
          subject: 'Expense & usage report');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not export the report: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBehaviour());
    final fuelTypes = {
      for (final v in widget.vehicles) v.fuelType.toLowerCase(),
    }.toList()
      ..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Analytics', style: theme.textTheme.headlineSmall),
              Text('Expense and usage summary', style: theme.textTheme.bodySmall),
            ]),
          ),
          if (!widget.canExport && _view == 0)
            IconButton(
              tooltip: 'Export (paid package)',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => showUpgradePrompt(context,
                  title: 'Report export is a paid feature',
                  message: 'Export your analytics as PDF or CSV with a paid package.'),
            ),
          if (widget.canExport && _view == 0)
            _exporting
                ? const SizedBox(
                    width: 24, height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : PopupMenuButton<bool>(
                    tooltip: 'Export',
                    icon: const Icon(Icons.ios_share_rounded),
                    onSelected: (pdf) => _export(pdf, report),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: true, child: Text('Export PDF')),
                      PopupMenuItem(value: false, child: Text('Export CSV')),
                    ],
                  ),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, icon: Icon(Icons.summarize_outlined), label: Text('Summary')),
            ButtonSegment(value: 1, icon: Icon(Icons.price_check_outlined), label: Text('Vehicle costs')),
          ],
          selected: {_view},
          onSelectionChanged: (v) => setState(() => _view = v.first),
        ),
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
        if (_view == 0) ...[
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
          if (_behaviour != null) ...[
            ('Top speed', _behaviour!.maxSpeedKmh == null ? '—' : Units.current.speed(_behaviour!.maxSpeedKmh!), null),
            ('Overspeeding', '${_behaviour!.overspeed}', 'events'),
            ('Hard braking', '${_behaviour!.hardBraking}', 'events'),
            ('Excess idling', _duration(_behaviour!.idlingSeconds.toDouble()), null),
          ],
        ]),
        if (widget.api != null && _behaviour == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Driving-behaviour figures (overspeeding, braking, idling) appear when you are online.',
              style: theme.textTheme.bodySmall,
            ),
          ),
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
        ] else ...[
        const SizedBox(height: 8),
        if (!widget.canFuelAlerts)
          const UpgradeBanner(
              title: 'Fuel anomaly alerts are part of a paid package',
              message: 'Get warned about leaks, theft or missed logs.')
        else
        FuelAlertsCard(
          anomalies: detectAllFuelAnomalies(
            widget.vehicles.where((v) => _filter.vehicleIds.isEmpty || _filter.vehicleIds.contains(v.id)),
            widget.fuel,
            widget.trips,
            days: 90,
          ),
          currency: widget.currency,
        ),
        if (!widget.canCosts)
          const UpgradeBanner(
              title: 'Vehicle cost dashboard',
              message: 'See what each vehicle really costs per km and which is cheapest to run.')
        else
        CostDashboard(
          report: buildCostReport(
            fuel: widget.fuel,
            services: widget.services,
            trips: widget.trips,
            vehicles: widget.vehicles,
            filter: _filter,
          ),
          currency: widget.currency,
        ),
        ],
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
