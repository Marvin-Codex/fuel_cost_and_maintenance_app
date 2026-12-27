import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/analytics/analytics_engine.dart';
import 'package:fuel_cost_and_maintenance_app/features/analytics/cost_engine.dart';
import 'package:fuel_cost_and_maintenance_app/features/analytics/fuel_anomalies.dart';
import 'package:fuel_cost_and_maintenance_app/models/fuel_record.dart';
import 'package:fuel_cost_and_maintenance_app/models/maintenance_record.dart';
import 'package:fuel_cost_and_maintenance_app/models/trip.dart';
import 'package:fuel_cost_and_maintenance_app/models/vehicle.dart';

Vehicle vehicle(String id, String name, {double tank = 0, double rated = 0}) => Vehicle(
      id: id,
      name: name,
      type: VehicleType.pickup,
      manufacturer: 'Toyota',
      model: name,
      year: 2024,
      engine: '2.8L',
      fuelType: 'petrol',
      tankCapacityLitres: tank,
      referenceConsumption: rated,
    );

FuelRecord fill(String id, String v, DateTime at, double litres, {double odo = 0, double cost = 0}) =>
    FuelRecord(id: id, vehicleId: v, litres: litres, cost: cost == 0 ? litres * 5000 : cost, odometer: odo, filledAt: at);

Trip trip(String id, String v, DateTime at, double km) => Trip(
      id: id,
      vehicleId: v,
      startLocation: 'A',
      destination: 'B',
      startedAt: at,
      endedAt: at.add(const Duration(hours: 1)),
      distanceKm: km,
    );

void main() {
  group('cost report', () {
    final cheap = vehicle('v1', 'Vitz');
    final dear = vehicle('v2', 'Hilux');
    final spare = vehicle('v3', 'Spare');
    final fuel = [
      fill('f1', 'v1', DateTime(2026, 3, 2), 10),
      fill('f2', 'v2', DateTime(2026, 3, 2), 30),
    ];
    final services = [
      MaintenanceRecord(id: 's1', vehicleId: 'v2', serviceType: 'Oil', serviceDate: DateTime(2026, 4, 1), odometerKm: 100, cost: 50000),
    ];
    final trips = [
      for (final v in ['v1', 'v2']) ...[
        trip('${v}a', v, DateTime(2026, 3, 3, 8), 50),
        trip('${v}b', v, DateTime(2026, 3, 4, 8), 50),
      ],
      trip('s', 'v3', DateTime(2026, 3, 5, 8), 2),
    ];

    test('cost per km, per trip and per month; cheapest ranked first', () {
      final r = buildCostReport(fuel: fuel, services: services, trips: trips, vehicles: [cheap, dear, spare]);
      final byName = {for (final v in r.vehicles) v.vehicle.name: v};
      expect(byName['Vitz']!.costPerKm, 500);
      expect(byName['Vitz']!.costPerTrip, 25000);
      expect(byName['Hilux']!.total, 200000);
      expect(byName['Hilux']!.costPerKm, 2000);
      expect(byName['Hilux']!.monthly.map((m) => m.month), ['2026-03', '2026-04']);
      expect(byName['Hilux']!.avgMonthly, 100000);
      expect(r.vehicles.first.vehicle.name, 'Vitz');
      expect(r.comparison!.cheapest.vehicle.name, 'Vitz');
      expect(r.comparison!.dearest!.vehicle.name, 'Hilux');
      expect(r.comparison!.savingPer100Km, 150000);
    });

    test('a vehicle with too little distance is not ranked', () {
      final r = buildCostReport(fuel: fuel, services: services, trips: trips, vehicles: [cheap, dear, spare]);
      final s = r.vehicles.firstWhere((v) => v.vehicle.id == 'v3');
      expect(s.comparable, isFalse);
      expect(s.rank, isNull);
    });

    test('falls back to the odometer span when there are no trips', () {
      final r = buildCostReport(
        fuel: [fill('a', 'v1', DateTime(2026, 3, 1), 10, odo: 1000), fill('b', 'v1', DateTime(2026, 3, 20), 10, odo: 1200)],
        services: const [],
        trips: const [],
        vehicles: [cheap],
      );
      expect(r.vehicles.single.distanceKm, 200);
      expect(r.vehicles.single.usesOdometer, isTrue);
    });

    test('date filter narrows the costs', () {
      final r = buildCostReport(
        fuel: fuel, services: services, trips: trips, vehicles: [cheap, dear],
        filter: AnalyticsFilter(from: DateTime(2026, 4, 1)),
      );
      expect(r.vehicles.firstWhere((v) => v.vehicle.id == 'v2').total, 50000);
    });
  });

  group('fuel anomalies (estimate from logged fuel vs logged trip distance)', () {
    final car = vehicle('v1', 'Premio', tank: 60, rated: 8);
    final start = DateTime(2026, 1, 1);

    // 20 L to start, then per cycle: 500 km of trips and a 40 L refill (8 L/100km). Not full tanks.
    ({List<FuelRecord> fuel, List<Trip> trips, DateTime last}) steady([int cycles = 8]) {
      final fuel = [fill('f0', 'v1', start, 20)];
      final trips = <Trip>[];
      var day = start;
      for (var i = 1; i <= cycles; i++) {
        trips.add(trip('t$i', 'v1', day.add(const Duration(days: 4, hours: 8)), 500));
        day = day.add(const Duration(days: 5));
        fuel.add(fill('f$i', 'v1', day, 40));
      }
      return (fuel: fuel, trips: trips, last: day);
    }

    test('normal use raises nothing', () {
      final h = steady();
      expect(detectFuelAnomalies(car, h.fuel, h.trips), isEmpty);
    });

    test('fuel logged far beyond the distance is flagged, as an estimate', () {
      final h = steady();
      for (var n = 1; n <= 3; n++) {
        h.fuel.add(fill('leak$n', 'v1', h.last.add(Duration(days: n)), 60));
      }
      final found = detectFuelAnomalies(car, h.fuel, h.trips);
      expect(found.map((a) => a.record.id), ['leak2', 'leak3']);
      expect(found.every((a) => a.kind == AnomalyKind.consumptionHigh && a.isEstimate), isTrue);
      expect(found.first.message, contains('Estimate'));
    });

    test('one big refill after a long drive is not flagged', () {
      final h = steady();
      h.trips.add(trip('long', 'v1', h.last.add(const Duration(days: 4, hours: 8)), 700));
      h.fuel.add(fill('big', 'v1', h.last.add(const Duration(days: 5)), 58));
      expect(detectFuelAnomalies(car, h.fuel, h.trips), isEmpty);
    });

    test('over-capacity refills are flagged', () {
      final h = steady()..fuel.add(fill('big', 'v1', DateTime(2026, 3, 1), 70));
      expect(detectFuelAnomalies(car, h.fuel, h.trips).map((a) => a.kind), contains(AnomalyKind.overCapacity));
    });

    test('with no trips there is nothing to compare', () {
      final fuel = [fill('a', 'v1', start, 40), fill('b', 'v1', start.add(const Duration(days: 3)), 40)];
      expect(detectFuelAnomalies(car, fuel, const []), isEmpty);
    });

    test('detectAll keeps only the recent window, newest first', () {
      final h = steady();
      for (var n = 1; n <= 3; n++) {
        h.fuel.add(fill('leak$n', 'v1', h.last.add(Duration(days: n)), 60));
      }
      final now = h.last.add(const Duration(days: 4));
      final all = detectAllFuelAnomalies([car], h.fuel, h.trips, days: 30, now: now);
      expect(all.map((a) => a.record.id), ['leak3', 'leak2']);
      expect(detectAllFuelAnomalies([car], h.fuel, h.trips, days: 1, now: now).map((a) => a.record.id), ['leak3']);
    });
  });
}
