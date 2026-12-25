import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/trips/road_snap.dart';
import 'package:fuel_cost_and_maintenance_app/models/gps_point.dart';

GpsPoint p(double lat, double lng, int s) => GpsPoint(
    latitude: lat, longitude: lng, timestamp: DateTime(2026, 12, 25, 8, 0, s));

void main() {
  test('only sparse stretches count as gaps', () {
    final pts = [
      p(0.3000, 32.5000, 0),
      p(0.3002, 32.5000, 5), // ~22 m: dense
      p(0.3200, 32.5000, 400), // ~2.2 km: sparse
      p(0.3201, 32.5000, 405), // ~11 m: dense
    ];
    final gaps = findTrailGaps(pts);
    expect(gaps.length, 1);
    expect(gaps.first.fromIndex, 1);
    expect(gaps.first.toIndex, 2);
    expect(gaps.first.straightMeters, greaterThan(2000));
  });

  test('a dense trail has no gaps', () {
    final pts = [for (var i = 0; i < 20; i++) p(0.3 + i * 0.0001, 32.5, i * 5)];
    expect(findTrailGaps(pts), isEmpty);
  });
}
