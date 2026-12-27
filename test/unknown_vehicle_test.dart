import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/models/trip.dart';
import 'package:fuel_cost_and_maintenance_app/services/access.dart';

Trip _trip(String vehicleId) => Trip(
      id: 't1',
      vehicleId: vehicleId,
      startLocation: 'A',
      destination: 'B',
      startedAt: DateTime(2026, 1, 1, 8),
      endedAt: DateTime(2026, 1, 1, 9),
      distanceKm: 12,
    );

void main() {
  test('a trip in an unknown vehicle is sent without any vehicle', () {
    expect(_trip(unknownVehicleId).toJson().containsKey('vehicle'), isFalse);
    expect(_trip('v-1').toJson()['vehicle'], 'v-1');
  });

  test('a trip the server holds without a vehicle comes back as unknown', () {
    final trip = Trip.fromJson('server-1', {
      'vehicle': null,
      'start_location': 'A',
      'destination': 'B',
      'started_at': '2026-01-01T08:00:00Z',
      'ended_at': '2026-01-01T09:00:00Z',
      'distance_km': '12',
    });
    expect(trip.vehicleId, unknownVehicleId);
  });

  test('only people who are not limited to assigned vehicles may record unknown ones', () {
    expect(const Access.offlineLocal().canRecordUnknownVehicle, isTrue);
    final assigned = Access.fromSnapshot({
      'permissions': ['trips.add', 'trips.view'],
      'vehicle_scope': 'assigned',
    });
    expect(assigned.canRecordTrip, isTrue);
    expect(assigned.canRecordUnknownVehicle, isFalse);
  });
}
