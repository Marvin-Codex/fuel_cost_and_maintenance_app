import '../../models/trip.dart';

/// A trip started without GPS: only the odometer reading at the start is known until it is finished.
class OdometerTripDraft {
  const OdometerTripDraft({
    required this.vehicleId,
    required this.startLocation,
    required this.destination,
    required this.startedAt,
    required this.startOdometerKm,
  });

  final String vehicleId;
  final String startLocation;
  final String destination;
  final DateTime startedAt;
  final int startOdometerKm;
}

/// Error text for a start reading, or null when it is fine.
String? validateStartOdometer(String raw) {
  final v = int.tryParse(raw.trim());
  if (v == null) return 'Enter the odometer reading as a whole number.';
  if (v < 0) return 'The odometer cannot be negative.';
  if (v > 9999999) return 'That odometer reading looks too high.';
  return null;
}

/// Error text for an end reading, or null when it is fine.
String? validateEndOdometer(OdometerTripDraft draft, String raw) {
  final v = int.tryParse(raw.trim());
  if (v == null) return 'Enter the odometer reading as a whole number.';
  if (v <= draft.startOdometerKm) {
    return 'The ending reading must be higher than the start (${draft.startOdometerKm} km).';
  }
  if (v - draft.startOdometerKm > 5000) {
    return 'That is over 5,000 km for one trip. Check the reading.';
  }
  return null;
}

/// The finished trip: distance is the difference between the two odometer readings.
Trip finishOdometerTrip(OdometerTripDraft draft, int endOdometerKm, DateTime now) {
  final ended = now.isAfter(draft.startedAt)
      ? now
      : draft.startedAt.add(const Duration(minutes: 1));
  final stamp = ended.millisecondsSinceEpoch;
  return Trip(
    id: 'trip-$stamp',
    vehicleId: draft.vehicleId,
    startLocation: draft.startLocation,
    destination: draft.destination,
    startedAt: draft.startedAt,
    endedAt: ended,
    distanceKm: (endOdometerKm - draft.startOdometerKm).toDouble(),
    startOdometerKm: draft.startOdometerKm,
    endOdometerKm: endOdometerKm,
    notes: 'Recorded by odometer (no GPS).',
    clientId: 'trip-$stamp',
  );
}
