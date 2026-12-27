import '../../models/fuel_record.dart';
import '../../models/trip.dart';
import '../../models/vehicle.dart';

/// Refills that look wrong, found on the phone (works offline). An ESTIMATE, using the same rules
/// as the server's `fuel/anomalies.py`: the litres logged over a stretch of history are compared
/// with the km of trips (of every kind) logged for the vehicle over the same stretch, allowing for
/// the tank having gone from empty to full inside it. Refills need not be full tanks.
enum AnomalyKind { consumptionHigh, volumeHigh, overCapacity }

class FuelAnomaly {
  const FuelAnomaly({
    required this.record,
    required this.vehicle,
    required this.kind,
    required this.severeLevel,
    required this.message,
    this.isEstimate = false,
  });

  final FuelRecord record;
  final Vehicle vehicle;
  final AnomalyKind kind;
  final bool severeLevel;
  final String message;
  final bool isEstimate;
}

const _ownTolerance = 1.2;
const _ratedTolerance = 1.5;
const _severeExtra = 0.4;
const _minWindowRanges = 3;
const _defaultRangeKm = 500.0;
const _defaultConsumption = 9.0;
const _ownMinKm = 1000.0;
const _ownMinRefills = 3;
const _volumeRatio = 1.6;
const _minFills = 4;
const _capacitySlack = 1.05;

double _median(List<double> values) {
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Index of the first element greater than [value] in `list[0..end)` (like Python's bisect_right).
int _upperBound<T extends Comparable>(List<T> list, T value, int end) {
  var lo = 0, hi = end;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (list[mid].compareTo(value) <= 0) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// Anomalies in one vehicle's refills, oldest first. Records without a date are ignored.
List<FuelAnomaly> detectFuelAnomalies(
  Vehicle vehicle,
  Iterable<FuelRecord> records,
  Iterable<Trip> trips,
) {
  final sorted = records.where((r) => r.vehicleId == vehicle.id && r.filledAt != null).toList()
    ..sort((a, b) => a.filledAt!.compareTo(b.filledAt!));
  final capacity = vehicle.tankCapacityLitres;
  final rated = vehicle.referenceConsumption;

  final tripList = trips.where((t) => t.vehicleId == vehicle.id).toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final tripDays = [for (final t in tripList) _day(t.startedAt)];
  final tripCum = <double>[];
  var running = 0.0;
  for (final t in tripList) {
    running += t.distanceKm;
    tripCum.add(running);
  }
  double cumKm(DateTime day) {
    final i = _upperBound(tripDays, day, tripDays.length);
    return i == 0 ? 0.0 : tripCum[i - 1];
  }

  final prefix = <double>[0.0];
  for (final r in sorted) {
    prefix.add(prefix.last + r.litres);
  }
  final cum = [for (final r in sorted) cumKm(_day(r.filledAt!))];

  final found = <FuelAnomaly>[];
  final volumes = <double>[];
  for (var i = 0; i < sorted.length; i++) {
    final r = sorted[i];
    final before = found.length;
    void add(AnomalyKind kind, bool severe, String message, {bool estimate = false}) => found.add(FuelAnomaly(
        record: r, vehicle: vehicle, kind: kind, severeLevel: severe, message: message, isEstimate: estimate));

    if (capacity > 0 && r.litres > capacity * _capacitySlack) {
      add(AnomalyKind.overCapacity, true,
          '${r.litres.toStringAsFixed(1)} L is more than the ${capacity.toStringAsFixed(0)} L tank can hold. Check the amount.');
    }

    if (i >= 1) {
      final range = capacity > 0
          ? capacity / (rated > 0 ? rated : _defaultConsumption) * 100
          : _defaultRangeKm;
      final minKm = (_minWindowRanges * range) < 100 ? 100.0 : _minWindowRanges * range;
      final j = _upperBound(cum, cum[i] - minKm, i) - 1;
      if (j >= 0) {
        double? baseline;
        var tolerance = _ratedTolerance;
        var basis = 'its rated';
        final historyKm = cum[j] - cum[0];
        if (j >= _ownMinRefills && historyKm >= _ownMinKm) {
          baseline = (prefix[j + 1] - prefix[1]) / historyKm * 100;
          tolerance = _ownTolerance;
          basis = 'its usual';
        } else if (rated > 0) {
          baseline = rated;
        }
        if (baseline != null && baseline > 0) {
          final driven = cum[i] - cum[j];
          final logged = prefix[i + 1] - prefix[j + 1];
          final expected = driven * baseline / 100;
          if (logged > capacity + expected * tolerance) {
            final high = logged > capacity + expected * (tolerance + _severeExtra);
            add(
              AnomalyKind.consumptionHigh,
              high,
              'Estimate: ${logged.toStringAsFixed(0)} L logged over ${driven.toStringAsFixed(0)} km of trips '
              '(about ${(logged / driven * 100).toStringAsFixed(1)} L/100km) against $basis ${baseline.toStringAsFixed(1)}'
              '${capacity > 0 ? ', with a ${capacity.toStringAsFixed(0)} L tank' : ''}. '
              'Could be a leak, fuel theft or a missed log, or trips that were not recorded.',
              estimate: true,
            );
          }
        }
      }
    }

    if (found.length == before && volumes.length >= _minFills) {
      final usual = _median(volumes);
      if (usual > 0 && r.litres > usual * _volumeRatio) {
        add(AnomalyKind.volumeHigh, false,
            '${r.litres.toStringAsFixed(1)} L is ${(r.litres / usual).toStringAsFixed(1)}x the usual refill of about ${usual.toStringAsFixed(0)} L.');
      }
    }
    volumes.add(r.litres);
  }
  return found;
}

/// Anomalies across every vehicle, newest first, optionally only the last [days] days.
List<FuelAnomaly> detectAllFuelAnomalies(
  Iterable<Vehicle> vehicles,
  Iterable<FuelRecord> records,
  Iterable<Trip> trips, {
  int? days,
  DateTime? now,
}) {
  final fuel = records.toList();
  final allTrips = trips.toList();
  final cutoff = days == null ? null : (now ?? DateTime.now()).subtract(Duration(days: days));
  final out = <FuelAnomaly>[
    for (final v in vehicles) ...detectFuelAnomalies(v, fuel, allTrips),
  ].where((a) => cutoff == null || !a.record.filledAt!.isBefore(cutoff)).toList()
    ..sort((a, b) => b.record.filledAt!.compareTo(a.record.filledAt!));
  return out;
}
