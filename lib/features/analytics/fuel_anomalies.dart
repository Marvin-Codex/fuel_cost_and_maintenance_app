import '../../models/fuel_record.dart';
import '../../models/vehicle.dart';

/// Refills that look wrong, found on the phone (works offline). Same rules as the server's
/// `fuel/anomalies.py`, except the app does not store the "full tank" flag, so each refill is
/// assumed to top the tank up: litres bought between two odometer readings are compared with
/// the distance driven between them.
enum AnomalyKind { consumptionHigh, volumeHigh, overCapacity }

class FuelAnomaly {
  const FuelAnomaly({
    required this.record,
    required this.vehicle,
    required this.kind,
    required this.severeLevel,
    required this.message,
  });

  final FuelRecord record;
  final Vehicle vehicle;
  final AnomalyKind kind;
  final bool severeLevel;
  final String message;
}

const _highRatio = 1.35;
const _severeRatio = 1.7;
const _ratedRatio = 1.6;
const _volumeRatio = 1.6;
const _minIntervals = 3;
const _minFills = 4;
const _capacitySlack = 1.05;

double _median(List<double> values) {
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

/// Anomalies in one vehicle's refills, oldest first. Records without a date are ignored.
List<FuelAnomaly> detectFuelAnomalies(Vehicle vehicle, Iterable<FuelRecord> records) {
  final sorted = records.where((r) => r.vehicleId == vehicle.id && r.filledAt != null).toList()
    ..sort((a, b) => a.filledAt!.compareTo(b.filledAt!));
  final capacity = vehicle.tankCapacityLitres;
  final rated = vehicle.referenceConsumption;
  final found = <FuelAnomaly>[];
  final intervals = <double>[];
  final volumes = <double>[];
  FuelRecord? anchor;
  var litresSince = 0.0;

  void add(FuelRecord r, AnomalyKind kind, bool severe, String message) =>
      found.add(FuelAnomaly(record: r, vehicle: vehicle, kind: kind, severeLevel: severe, message: message));

  for (final r in sorted) {
    final before = found.length;
    if (capacity > 0 && r.litres > capacity * _capacitySlack) {
      add(r, AnomalyKind.overCapacity, true,
          '${r.litres.toStringAsFixed(1)} L is more than the ${capacity.toStringAsFixed(0)} L tank can hold. Check the amount.');
    }
    litresSince += r.litres;
    if (r.hasOdometer) {
      final a = anchor;
      if (a != null && r.odometer > a.odometer) {
        final km = r.odometer - a.odometer;
        final l100 = litresSince / km * 100;
        double? usual;
        double limit = _highRatio;
        String basis = 'its usual';
        if (intervals.length >= _minIntervals) {
          usual = _median(intervals);
        } else if (rated > 0) {
          usual = rated;
          limit = _ratedRatio;
          basis = 'its rated';
        }
        if (usual != null && usual > 0 && l100 > usual * limit) {
          final ratio = l100 / usual;
          final severe = ratio >= (basis == 'its usual' ? _severeRatio : _severeRatio + 0.2);
          add(r, AnomalyKind.consumptionHigh, severe,
              '${l100.toStringAsFixed(1)} L/100km over the last ${km.round()} km, '
              '${ratio.toStringAsFixed(1)}x $basis ${usual.toStringAsFixed(1)}. '
              'Could be a leak, fuel theft or a missed log.');
        }
        intervals.add(l100);
      }
      anchor = r;
      litresSince = 0;
    }
    if (found.length == before && volumes.length >= _minFills) {
      final usual = _median(volumes);
      if (usual > 0 && r.litres > usual * _volumeRatio) {
        add(r, AnomalyKind.volumeHigh, false,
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
  Iterable<FuelRecord> records, {
  int? days,
  DateTime? now,
}) {
  final all = records.toList();
  final cutoff = days == null ? null : (now ?? DateTime.now()).subtract(Duration(days: days));
  final out = <FuelAnomaly>[
    for (final v in vehicles) ...detectFuelAnomalies(v, all),
  ].where((a) => cutoff == null || !a.record.filledAt!.isBefore(cutoff)).toList()
    ..sort((a, b) => b.record.filledAt!.compareTo(a.record.filledAt!));
  return out;
}
