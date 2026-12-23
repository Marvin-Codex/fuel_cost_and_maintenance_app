/// Offline mirror of the backend's odometer tracking (`backend/vehicles/odometer.py`).
///
/// [km] is always the best current figure: the last real reading plus the distance driven since.
/// A real reading corrects it (up or down) and teaches [factor] how far summed trip distances drift
/// from the truth. Service reminders compare [km] with a due reading, so it has to keep moving.
class OdometerState {
  const OdometerState({
    required this.km,
    required this.confirmedKm,
    this.factor = 1.0,
    this.updatedAt,
  });

  final int km;
  final int confirmedKm;
  final double factor;
  final DateTime? updatedAt;

  bool get isEstimated => km > confirmedKm;

  OdometerState copyWith({int? km, int? confirmedKm, double? factor, DateTime? updatedAt}) =>
      OdometerState(
        km: km ?? this.km,
        confirmedKm: confirmedKm ?? this.confirmedKm,
        factor: factor ?? this.factor,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

const int minEstimateForLearningKm = 20;
const double factorMin = 0.8;
const double factorMax = 1.25;
const int maxReadingKm = 9999999;

/// Error text for a typed reading, or null when it is acceptable.
String? validateReading(OdometerState? state, String raw) {
  final v = int.tryParse(raw.trim());
  if (v == null) return 'Enter the odometer as a whole number of kilometres.';
  if (v < 0 || v > maxReadingKm) return 'That odometer reading does not look right.';
  final confirmed = state?.confirmedKm ?? 0;
  if (v < confirmed) {
    return 'That is lower than the last reading you confirmed ($confirmed km).';
  }
  return null;
}

/// A real dashboard reading. Null if it is below the last confirmed one.
OdometerState? applyReading(OdometerState s, int reading, DateTime now) {
  if (reading < s.confirmedKm) return null;
  final estimatedSince = s.km - s.confirmedKm;
  final actualSince = reading - s.confirmedKm;
  var factor = s.factor;
  if (estimatedSince >= minEstimateForLearningKm) {
    final ratio = (actualSince / estimatedSince).clamp(factorMin, factorMax).toDouble();
    factor = double.parse(((s.factor + ratio) / 2).toStringAsFixed(4));
  }
  return OdometerState(km: reading, confirmedKm: reading, factor: factor, updatedAt: now);
}

/// A trip finished without any reading: add its distance, scaled by what past readings taught us.
OdometerState withEstimatedDistance(OdometerState s, double distanceKm, DateTime now) {
  if (distanceKm <= 0) return s;
  final added = (distanceKm * s.factor).round();
  return added <= 0 ? s : s.copyWith(km: s.km + added, updatedAt: now);
}
