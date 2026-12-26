import '../../models/fuel_record.dart';
import '../../models/maintenance_record.dart';
import '../../models/trip.dart';
import '../../models/vehicle.dart';
import 'analytics_engine.dart';

/// Distance a vehicle needs before it is ranked, so one short trip cannot win on a meaningless number.
const minCompareKm = 50.0;

class MonthCost {
  MonthCost(this.month);
  final String month; // yyyy-MM
  double fuel = 0;
  double maintenance = 0;
  double distanceKm = 0;
  int trips = 0;
  double get total => fuel + maintenance;
  double? get costPerKm => distanceKm > 0 ? total / distanceKm : null;
}

class VehicleCost {
  VehicleCost(this.vehicle);
  final Vehicle vehicle;
  double fuel = 0;
  double maintenance = 0;
  double tripKm = 0;
  int trips = 0;
  final List<int> odometers = [];
  final Map<String, MonthCost> months = {};
  int? rank;

  double get total => fuel + maintenance;

  /// Trips first; otherwise the odometer span of its refills and services.
  double get distanceKm {
    if (tripKm > 0) return tripKm;
    if (odometers.length >= 2) {
      final span = odometers.reduce((a, b) => a > b ? a : b) - odometers.reduce((a, b) => a < b ? a : b);
      if (span > 0) return span.toDouble();
    }
    return 0;
  }

  bool get usesOdometer => tripKm <= 0 && distanceKm > 0;
  bool get comparable => distanceKm >= minCompareKm;
  double? get costPerKm => distanceKm > 0 ? total / distanceKm : null;
  double? get fuelCostPerKm => distanceKm > 0 ? fuel / distanceKm : null;
  double? get avgTripKm => trips > 0 ? tripKm / trips : null;

  /// What an average trip costs to run: cost per km times the average trip length.
  double? get costPerTrip {
    final perKm = costPerKm, trip = avgTripKm;
    return perKm == null || trip == null ? null : perKm * trip;
  }

  double? get avgMonthly => months.isEmpty ? null : total / months.length;
  List<MonthCost> get monthly => (months.values.toList()..sort((a, b) => a.month.compareTo(b.month)));
}

class CostComparison {
  const CostComparison({required this.cheapest, this.dearest});
  final VehicleCost cheapest;
  final VehicleCost? dearest;
  double? get savingPer100Km => dearest == null || cheapest.costPerKm == null || dearest!.costPerKm == null
      ? null
      : (dearest!.costPerKm! - cheapest.costPerKm!) * 100;
}

class CostReport {
  const CostReport(this.vehicles, this.comparison);
  final List<VehicleCost> vehicles; // ranked ones first, then the rest by name
  final CostComparison? comparison;
}

String _month(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// Cost per km, per trip and per month for each vehicle, ranked cheapest first.
/// Uses the filter's dates and vehicles; trips without a stored vehicle are not part of any vehicle.
CostReport buildCostReport({
  required List<FuelRecord> fuel,
  required List<MaintenanceRecord> services,
  required List<Trip> trips,
  required List<Vehicle> vehicles,
  AnalyticsFilter filter = const AnalyticsFilter(),
}) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  bool dateOk(DateTime d) {
    final x = day(d);
    if (filter.from != null && x.isBefore(day(filter.from!))) return false;
    if (filter.to != null && x.isAfter(day(filter.to!))) return false;
    return true;
  }

  final scoped = vehicles.where((v) => filter.vehicleIds.isEmpty || filter.vehicleIds.contains(v.id));
  final rows = {for (final v in scoped) v.id: VehicleCost(v)};
  MonthCost month(VehicleCost row, DateTime d) => row.months.putIfAbsent(_month(d), () => MonthCost(_month(d)));

  for (final r in fuel) {
    final row = rows[r.vehicleId], when = r.filledAt;
    if (row == null) continue;
    if (when == null ? (filter.from != null || filter.to != null) : !dateOk(when)) continue;
    row.fuel += r.cost;
    if (when != null) month(row, when).fuel += r.cost;
    if (r.hasOdometer) row.odometers.add(r.odometer.round());
  }
  for (final r in services) {
    final row = rows[r.vehicleId];
    if (row == null || !dateOk(r.serviceDate)) continue;
    row.maintenance += r.cost;
    month(row, r.serviceDate).maintenance += r.cost;
    if (r.odometerKm > 0) row.odometers.add(r.odometerKm);
  }
  for (final t in trips) {
    final row = rows[t.vehicleId];
    if (row == null || !dateOk(t.startedAt)) continue;
    row.trips++;
    row.tripKm += t.distanceKm;
    final m = month(row, t.startedAt);
    m.distanceKm += t.distanceKm;
    m.trips++;
  }

  final all = rows.values.toList();
  final ranked = all.where((r) => r.comparable && r.costPerKm != null).toList()
    ..sort((a, b) => a.costPerKm!.compareTo(b.costPerKm!));
  for (var i = 0; i < ranked.length; i++) {
    ranked[i].rank = i + 1;
  }
  final rest = all.where((r) => r.rank == null).toList()..sort((a, b) => a.vehicle.name.compareTo(b.vehicle.name));
  final comparison = ranked.isEmpty
      ? null
      : CostComparison(cheapest: ranked.first, dearest: ranked.length > 1 ? ranked.last : null);
  return CostReport([...ranked, ...rest], comparison);
}
