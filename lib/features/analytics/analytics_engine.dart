import '../../models/fuel_record.dart';
import '../../models/maintenance_record.dart';
import '../../models/trip.dart';
import '../../models/vehicle.dart';

/// Offline analytics: every total is computed on the phone from the local stores, so the page
/// works without a connection and always matches what the person sees in the other screens.
enum AnalyticsGroup { day, week, month, year, vehicle, fuelType, serviceType }

enum AnalyticsSort {
  label,
  totalExpense,
  fuelCost,
  maintenanceCost,
  fuelLitres,
  tripCount,
  distanceKm,
  duration,
  avgSpeed,
  costPerKm,
}

class AnalyticsFilter {
  const AnalyticsFilter({
    this.from,
    this.to,
    this.vehicleIds = const {},
    this.fuelType,
    this.group = AnalyticsGroup.month,
    this.sort = AnalyticsSort.label,
    this.descending = false,
  });

  final DateTime? from;
  final DateTime? to; // inclusive (whole day)
  final Set<String> vehicleIds; // empty = every vehicle
  final String? fuelType;
  final AnalyticsGroup group;
  final AnalyticsSort sort;
  final bool descending;

  AnalyticsFilter copyWith({
    DateTime? from,
    DateTime? to,
    bool clearDates = false,
    Set<String>? vehicleIds,
    String? fuelType,
    bool clearFuelType = false,
    AnalyticsGroup? group,
    AnalyticsSort? sort,
    bool? descending,
  }) =>
      AnalyticsFilter(
        from: clearDates ? null : (from ?? this.from),
        to: clearDates ? null : (to ?? this.to),
        vehicleIds: vehicleIds ?? this.vehicleIds,
        fuelType: clearFuelType ? null : (fuelType ?? this.fuelType),
        group: group ?? this.group,
        sort: sort ?? this.sort,
        descending: descending ?? this.descending,
      );
}

class AnalyticsBucket {
  AnalyticsBucket(this.label);
  final String label;
  double fuelCost = 0;
  double fuelLitres = 0;
  int fillUps = 0;
  double maintenanceCost = 0;
  int serviceCount = 0;
  int tripCount = 0;
  double distanceKm = 0;
  double durationSeconds = 0;
  double timedDistanceKm = 0;
  double longestTripKm = 0;
  double tripFuelLitres = 0;
  double distanceWithFuelKm = 0;

  double get totalExpense => fuelCost + maintenanceCost;
  double? get avgFuelPrice => fuelLitres > 0 ? fuelCost / fuelLitres : null;
  double? get avgServiceCost =>
      serviceCount > 0 ? maintenanceCost / serviceCount : null;
  double? get avgTripKm => tripCount > 0 ? distanceKm / tripCount : null;
  double? get avgTripSeconds =>
      tripCount > 0 && durationSeconds > 0 ? durationSeconds / tripCount : null;
  double? get avgSpeedKmh =>
      durationSeconds > 0 ? timedDistanceKm / (durationSeconds / 3600) : null;
  double? get costPerKm => distanceKm > 0 ? totalExpense / distanceKm : null;
  double? get fuelCostPerKm => distanceKm > 0 ? fuelCost / distanceKm : null;
  double? get consumptionL100 => distanceWithFuelKm > 0
      ? tripFuelLitres / distanceWithFuelKm * 100
      : null;

  void addFuel(FuelRecord r) {
    fuelCost += r.cost;
    fuelLitres += r.litres;
    fillUps++;
  }

  void addService(MaintenanceRecord r) {
    maintenanceCost += r.cost;
    serviceCount++;
  }

  void addTrip(Trip t) {
    tripCount++;
    distanceKm += t.distanceKm;
    if (t.distanceKm > longestTripKm) longestTripKm = t.distanceKm;
    if (t.durationSeconds > 0 && t.distanceKm > 0) {
      durationSeconds += t.durationSeconds;
      timedDistanceKm += t.distanceKm;
    }
    final litres = t.fuelConsumedLiters;
    if (litres != null && litres > 0 && t.distanceKm > 0) {
      tripFuelLitres += litres;
      distanceWithFuelKm += t.distanceKm;
    }
  }

  double? value(AnalyticsSort key) => switch (key) {
        AnalyticsSort.label => null,
        AnalyticsSort.totalExpense => totalExpense,
        AnalyticsSort.fuelCost => fuelCost,
        AnalyticsSort.maintenanceCost => maintenanceCost,
        AnalyticsSort.fuelLitres => fuelLitres,
        AnalyticsSort.tripCount => tripCount.toDouble(),
        AnalyticsSort.distanceKm => distanceKm,
        AnalyticsSort.duration => durationSeconds,
        AnalyticsSort.avgSpeed => avgSpeedKmh,
        AnalyticsSort.costPerKm => costPerKm,
      };
}

class AnalyticsReport {
  AnalyticsReport(this.totals, this.groups, this.fuelByType, this.serviceByType);
  final AnalyticsBucket totals;
  final List<AnalyticsBucket> groups;
  final List<AnalyticsBucket> fuelByType;
  final List<AnalyticsBucket> serviceByType;
}

String _isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String periodKey(DateTime d, AnalyticsGroup g) {
  switch (g) {
    case AnalyticsGroup.day:
      return _isoDay(d);
    case AnalyticsGroup.week:
      final monday = DateTime(d.year, d.month, d.day)
          .subtract(Duration(days: d.weekday - 1));
      return _isoDay(monday);
    case AnalyticsGroup.month:
      return '${d.year}-${d.month.toString().padLeft(2, '0')}';
    default:
      return '${d.year}';
  }
}

bool _isTime(AnalyticsGroup g) =>
    g == AnalyticsGroup.day ||
    g == AnalyticsGroup.week ||
    g == AnalyticsGroup.month ||
    g == AnalyticsGroup.year;

AnalyticsReport buildReport({
  required List<FuelRecord> fuel,
  required List<MaintenanceRecord> services,
  required List<Trip> trips,
  required List<Vehicle> vehicles,
  required AnalyticsFilter filter,
}) {
  final byId = {for (final v in vehicles) v.id: v};
  final fuelType = filter.fuelType?.toLowerCase();

  bool vehicleOk(String id) {
    if (filter.vehicleIds.isNotEmpty && !filter.vehicleIds.contains(id)) {
      return false;
    }
    if (fuelType != null &&
        (byId[id]?.fuelType.toLowerCase() ?? '') != fuelType) {
      return false;
    }
    return true;
  }

  bool dateOk(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (filter.from != null &&
        day.isBefore(DateTime(filter.from!.year, filter.from!.month, filter.from!.day))) {
      return false;
    }
    if (filter.to != null &&
        day.isAfter(DateTime(filter.to!.year, filter.to!.month, filter.to!.day))) {
      return false;
    }
    return true;
  }

  final totals = AnalyticsBucket('Total');
  final groups = <String, AnalyticsBucket>{};
  final fuelByType = <String, AnalyticsBucket>{};
  final serviceByType = <String, AnalyticsBucket>{};
  AnalyticsBucket bucket(String label) =>
      groups.putIfAbsent(label, () => AnalyticsBucket(label));

  String labelFor(DateTime day, String vehicleId, String kind) {
    if (_isTime(filter.group)) return periodKey(day, filter.group);
    if (filter.group == AnalyticsGroup.vehicle) {
      final v = byId[vehicleId];
      return v == null ? 'Unknown vehicle' : v.label;
    }
    return kind.isEmpty ? 'unknown' : kind;
  }

  for (final r in fuel) {
    final when = r.filledAt;
    if (!vehicleOk(r.vehicleId) || (when != null && !dateOk(when))) continue;
    if ((filter.from != null || filter.to != null) && when == null) continue;
    final day = when ?? DateTime.now();
    final type = (byId[r.vehicleId]?.fuelType ?? 'unknown').toLowerCase();
    totals.addFuel(r);
    bucket(labelFor(day, r.vehicleId, type)).addFuel(r);
    fuelByType.putIfAbsent(type, () => AnalyticsBucket(type)).addFuel(r);
  }
  for (final r in services) {
    if (!vehicleOk(r.vehicleId) || !dateOk(r.serviceDate)) continue;
    totals.addService(r);
    final kind = filter.group == AnalyticsGroup.serviceType
        ? r.serviceType
        : (byId[r.vehicleId]?.fuelType ?? '').toLowerCase();
    bucket(labelFor(r.serviceDate, r.vehicleId, kind)).addService(r);
    serviceByType.putIfAbsent(r.serviceType, () => AnalyticsBucket(r.serviceType)).addService(r);
  }
  if (filter.group != AnalyticsGroup.serviceType) {
    for (final t in trips) {
      if (!vehicleOk(t.vehicleId) || !dateOk(t.startedAt)) continue;
      totals.addTrip(t);
      final kind = (byId[t.vehicleId]?.fuelType ?? '').toLowerCase();
      bucket(labelFor(t.startedAt, t.vehicleId, kind)).addTrip(t);
    }
  } else {
    for (final t in trips) {
      if (vehicleOk(t.vehicleId) && dateOk(t.startedAt)) totals.addTrip(t);
    }
  }

  final rows = groups.values.toList();
  final present = <AnalyticsBucket>[];
  final missing = <AnalyticsBucket>[];
  for (final b in rows) {
    (filter.sort == AnalyticsSort.label || b.value(filter.sort) != null
            ? present
            : missing)
        .add(b);
  }
  present.sort((a, b) {
    final c = filter.sort == AnalyticsSort.label
        ? a.label.compareTo(b.label)
        : a.value(filter.sort)!.compareTo(b.value(filter.sort)!);
    return filter.descending ? -c : c;
  });

  List<AnalyticsBucket> bySpend(Map<String, AnalyticsBucket> m) =>
      m.values.toList()..sort((a, b) => b.totalExpense.compareTo(a.totalExpense));

  return AnalyticsReport(totals, [...present, ...missing], bySpend(fuelByType),
      bySpend(serviceByType));
}
