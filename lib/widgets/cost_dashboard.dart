import 'package:flutter/material.dart';

import '../features/analytics/cost_engine.dart';
import '../features/analytics/fuel_anomalies.dart';
import '../services/units.dart';

String _money(String currency, double v) {
  final s = v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return '$currency $s';
}

/// Refills that look wrong (leak, theft, missed log). Shows nothing when there are none.
class FuelAlertsCard extends StatelessWidget {
  const FuelAlertsCard({super.key, required this.anomalies, required this.currency, this.limit = 6});

  final List<FuelAnomaly> anomalies;
  final String currency;
  final int limit;

  @override
  Widget build(BuildContext context) {
    if (anomalies.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    const amber = Color(0xFFE0A93B);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: amber.withOpacity(0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.warning_amber_rounded, color: amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Unusual fuel use (${anomalies.length})', style: theme.textTheme.titleMedium),
            ),
          ]),
          for (final a in anomalies.take(limit))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 3,
                  height: 52,
                  margin: const EdgeInsets.only(right: 10),
                  color: a.severeLevel ? theme.colorScheme.error : amber,
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${a.vehicle.label} · ${_day(a.record.filledAt!)}${a.isEstimate ? ' · ESTIMATE' : ''}',
                      style: theme.textTheme.labelLarge,
                    ),
                    Text(a.message, style: theme.textTheme.bodySmall),
                    Text(
                      '${Units.current.volume(a.record.litres)} · ${_money(currency, a.record.cost)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Cost per km / trip / month for each vehicle, and which one is cheapest to run.
class CostDashboard extends StatelessWidget {
  const CostDashboard({super.key, required this.report, required this.currency});

  final CostReport report;
  final String currency;

  String _perKm(double? perKm) => perKm == null
      ? '—'
      : '${_money(currency, perKm / Units.current.distanceValue(1))}/${Units.current.distanceUnit}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = report.comparison;
    final widest = report.vehicles
        .map((v) => v.comparable ? (v.costPerKm ?? 0) : 0.0)
        .fold<double>(1, (a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (report.vehicles.isEmpty)
        const Text('No vehicles match these filters.')
      else if (c == null)
        Text(
          'Record at least ${Units.current.distance(minCompareKm, digits: 0)} of trips on a vehicle to rank it.',
          style: theme.textTheme.bodySmall,
        )
      else
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('CHEAPEST TO RUN', style: theme.textTheme.labelSmall),
              const SizedBox(height: 2),
              Text(c.cheapest.vehicle.label,
                  style: theme.textTheme.headlineSmall?.copyWith(color: Colors.green.shade400)),
              Text(
                '${_perKm(c.cheapest.costPerKm)} all-in'
                '${c.dearest == null ? '' : ' · ${c.dearest!.vehicle.label} costs ${_perKm(c.dearest!.costPerKm)}, '
                    '${_money(currency, c.savingPer100Km! / Units.current.distanceValue(1))} more per 100 ${Units.current.distanceUnit}'}',
                style: theme.textTheme.bodySmall,
              ),
            ]),
          ),
        ),
      if (report.vehicles.isNotEmpty) ...[
        Text('Cost per ${Units.current.distanceUnit}', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final v in report.vehicles)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: Text('${v.rank == null ? '' : '#${v.rank} '}${v.vehicle.label}',
                    overflow: TextOverflow.ellipsis),
              ),
              Expanded(
                flex: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 9,
                    value: v.comparable && v.costPerKm != null ? (v.costPerKm! / widest).clamp(0.0, 1.0) : 0,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  v.comparable ? _perKm(v.costPerKm) : 'not enough data',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ]),
          ),
        const SizedBox(height: 12),
      ],
      for (final v in report.vehicles) _VehicleCostCard(cost: v, currency: currency, perKm: _perKm),
      Text(
        'Cost = fuel + service. Cost per trip is the cost per ${Units.current.distanceUnit} times the vehicle\'s '
        'average trip length. Bars: fuel and service per month.',
        style: theme.textTheme.bodySmall,
      ),
    ]);
  }
}

class _VehicleCostCard extends StatelessWidget {
  const _VehicleCostCard({required this.cost, required this.currency, required this.perKm});

  final VehicleCost cost;
  final String currency;
  final String Function(double?) perKm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(k, style: theme.textTheme.bodySmall),
            Flexible(child: Text(v, textAlign: TextAlign.right)),
          ]),
        );
    final months = cost.monthly;
    final maxMonth = months.fold<double>(1, (a, m) => m.total > a ? m.total : a);
    final best = cost.rank == 1;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: best ? Colors.green.shade600 : Colors.transparent),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(cost.vehicle.label, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          row('Total cost', _money(currency, cost.total)),
          row('Fuel / service', '${_money(currency, cost.fuel)} / ${_money(currency, cost.maintenance)}'),
          row('Distance',
              cost.distanceKm > 0
                  ? '${Units.current.distance(cost.distanceKm, digits: 1)}${cost.usesOdometer ? ' (odometer)' : ''}'
                  : '—'),
          row('Per ${Units.current.distanceUnit}', perKm(cost.costPerKm)),
          row('Per trip',
              cost.costPerTrip == null ? '—' : '${_money(currency, cost.costPerTrip!)} · ${cost.trips} trips'),
          row('Per month', cost.avgMonthly == null ? '—' : _money(currency, cost.avgMonthly!)),
          if (months.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 96,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final m in months)
                    Tooltip(
                      message: '${m.month}: ${_money(currency, m.total)}',
                      child: Container(
                        width: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (m.total > 0)
                            SizedBox(
                              height: (72 * m.total / maxMonth).clamp(2.0, 72.0),
                              child: Column(children: [
                                if (m.maintenance > 0)
                                  Expanded(flex: m.maintenance.round().clamp(1, 1 << 30), child: Container(color: const Color(0xFFE0A93B))),
                                if (m.fuel > 0)
                                  Expanded(flex: m.fuel.round().clamp(1, 1 << 30), child: Container(color: theme.colorScheme.primary)),
                              ]),
                            ),
                          const SizedBox(height: 4),
                          Text(m.month.substring(2), style: const TextStyle(fontSize: 8)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
