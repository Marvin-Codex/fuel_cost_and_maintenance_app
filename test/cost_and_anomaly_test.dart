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

  group('fuel anomalies', () {
    final car = vehicle('v1', 'Premio');

    List<FuelRecord> steady() {
      var odo = 1000.0;
      var day = DateTime(2026, 1, 1);
      final out = [fill('f0', 'v1', day, 40, odo: odo)];
      for (var i = 1; i <= 5; i++) {
        odo += 100;
        day = day.add(const Duration(days: 5));
        out.add(fill('f$i', 'v1', day, 8, odo: odo));
      }
      return out;
    }

    test('normal use raises nothing', () {
      expect(detectFuelAnomalies(car, steady()), isEmpty);
    });

    test('a refill far above usual consumption is flagged as severe', () {
      final records = steady()..add(fill('bad', 'v1', DateTime(2026, 2, 1), 20, odo: 1600));
      final found = detectFuelAnomalies(car, records);
      expect(found.map((a) => (a.record.id, a.kind)), [('bad', AnomalyKind.consumptionHigh)]);
      expect(found.single.severeLevel, isTrue);
    });

    test('over-capacity and unusually large refills', () {
      final big = vehicle('v1', 'Premio', tank: 45);
      final records = steady()..add(fill('big', 'v1', DateTime(2026, 2, 1), 60));
      expect(detectFuelAnomalies(big, records).map((a) => a.kind), [AnomalyKind.overCapacity]);
      expect(detectFuelAnomalies(car, records).map((a) => a.kind), [AnomalyKind.volumeHigh]);
    });

    test('a new vehicle is judged by its rating, and needs odometer readings', () {
      final rated = vehicle('v1', 'Premio', rated: 8);
      final odo = [fill('a', 'v1', DateTime(2026, 1, 1), 40, odo: 1000), fill('b', 'v1', DateTime(2026, 1, 9), 30, odo: 1100)];
      expect(detectFuelAnomalies(rated, odo).map((a) => a.kind), [AnomalyKind.consumptionHigh]);
      final none = [fill('a', 'v1', DateTime(2026, 1, 1), 40), fill('b', 'v1', DateTime(2026, 1, 9), 30)];
      expect(detectFuelAnomalies(rated, none), isEmpty);
    });

    test('detectAll keeps only the recent window, newest first', () {
      final now = DateTime(2026, 3, 1);
      final records = steady()
        ..add(fill('old', 'v1', DateTime(2026, 1, 27), 20, odo: 1600))
        ..add(fill('new', 'v1', DateTime(2026, 2, 25), 20, odo: 1700));
      final found = detectAllFuelAnomalies([car], records, days: 30, now: now);
      expect(found.map((a) => a.record.id), ['new']);
    });
  });
}
