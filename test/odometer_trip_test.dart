import 'package:flutter_test/flutter_test.dart';

import 'package:fuel_cost_and_maintenance_app/features/trips/odometer_trip.dart';

void main() {
  final draft = OdometerTripDraft(
    vehicleId: 'v1',
    startLocation: 'Ntinda',
    destination: 'Entebbe',
    startedAt: DateTime.utc(2026, 12, 20, 8),
    startOdometerKm: 10000,
  );

  test('start reading must be a sensible whole number', () {
    expect(validateStartOdometer('10000'), isNull);
    expect(validateStartOdometer(' 52 '), isNull);
    expect(validateStartOdometer('abc'), isNotNull);
    expect(validateStartOdometer('12.5'), isNotNull);
    expect(validateStartOdometer('-1'), isNotNull);
    expect(validateStartOdometer('99999999'), isNotNull);
  });

  test('end reading must be above the start and plausible', () {
    expect(validateEndOdometer(draft, '10032'), isNull);
    expect(validateEndOdometer(draft, '10000'), isNotNull);
    expect(validateEndOdometer(draft, '9990'), isNotNull);
    expect(validateEndOdometer(draft, 'x'), isNotNull);
    expect(validateEndOdometer(draft, '20000'), isNotNull);
  });

  test('finishing builds a trip whose distance is the odometer difference', () {
    final trip = finishOdometerTrip(draft, 10032, DateTime.utc(2026, 12, 20, 8, 48));
    expect(trip.distanceKm, 32);
    expect(trip.startOdometerKm, 10000);
    expect(trip.endOdometerKm, 10032);
    expect(trip.durationSeconds, 48 * 60);
    expect(trip.averageSpeedKmh, closeTo(40, 0.01));
    expect(trip.vehicleId, 'v1');
  });

  test('a clock that is behind the start still gives a valid trip', () {
    final trip = finishOdometerTrip(draft, 10005, DateTime.utc(2026, 12, 20, 7));
    expect(trip.endedAt.isAfter(trip.startedAt), isTrue);
  });
}
