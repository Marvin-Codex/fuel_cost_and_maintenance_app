import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/analytics/analytics_engine.dart';
import 'package:fuel_cost_and_maintenance_app/features/analytics/analytics_export.dart';
import 'package:fuel_cost_and_maintenance_app/models/fuel_record.dart';
import 'package:fuel_cost_and_maintenance_app/models/maintenance_record.dart';
import 'package:fuel_cost_and_maintenance_app/models/trip.dart';

void main() {
  final fuel = [
    FuelRecord(id: 'f1', vehicleId: 'v1', litres: 10, cost: 50000, odometer: 0, filledAt: DateTime(2026, 1, 5)),
    FuelRecord(id: 'f2', vehicleId: 'v1', litres: 20, cost: 104000, odometer: 0, filledAt: DateTime(2026, 2, 5)),
  ];
  final services = [
    MaintenanceRecord(id: 's1', vehicleId: 'v1', serviceType: 'Oil Change', serviceDate: DateTime(2026, 2, 10), odometerKm: 1100, cost: 100000),
  ];
  final trips = [
    Trip(id: 't1', vehicleId: 'v1', startLocation: 'A', destination: 'B', startedAt: DateTime(2026, 2, 7, 8), endedAt: DateTime(2026, 2, 7, 9), distanceKm: 60, fuelConsumedLiters: 6),
  ];

  exportTests();

  test('totals combine fuel, service and trips (no vehicles needed for totals)', () {
    final r = buildReport(fuel: fuel, services: services, trips: trips, vehicles: const [], filter: const AnalyticsFilter());
    expect(r.totals.totalExpense, 254000);
    expect(r.totals.fillUps, 2);
    expect(r.totals.distanceKm, 60);
    expect(r.totals.avgSpeedKmh, 60);
    expect(r.totals.consumptionL100, 10);
  });

  test('date filter and month grouping', () {
    final r = buildReport(
      fuel: fuel, services: services, trips: trips, vehicles: const [],
      filter: AnalyticsFilter(from: DateTime(2026, 2, 1)),
    );
    expect(r.totals.fillUps, 1);
    expect(r.groups.map((g) => g.label), ['2026-02']);
  });

  test('sorting by spend descending', () {
    final r = buildReport(
      fuel: fuel, services: services, trips: trips, vehicles: const [],
      filter: const AnalyticsFilter(sort: AnalyticsSort.totalExpense, descending: true),
    );
    expect(r.groups.first.label, '2026-02');
    expect(r.serviceByType.first.label, 'Oil Change');
  });
}

void exportTests() {
  test('CSV has a header, one row per group and a total row', () {
    final r = buildReport(
      fuel: [FuelRecord(id: 'f', vehicleId: 'v', litres: 10, cost: 50000, odometer: 0, filledAt: DateTime(2026, 1, 5))],
      services: const [], trips: const [], vehicles: const [], filter: const AnalyticsFilter(),
    );
    final lines = buildCsv(r, 'UGX', behaviour: const Behaviour(overspeed: 3)).trim().split('\n');
    expect(lines.first, startsWith('"Group","Total spend"'));
    expect(lines[1], startsWith('"2026-01","UGX 50,000"'));
    expect(lines[2], startsWith('"TOTAL"'));
    expect(lines.last, '"Excess idling","—"');
    expect(lines.any((l) => l.startsWith('"Overspeed events","3"')), isTrue);
  });
}
