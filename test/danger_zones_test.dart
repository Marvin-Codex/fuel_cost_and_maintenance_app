import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/map/danger_zones.dart';
import 'package:fuel_cost_and_maintenance_app/features/map/map_models.dart';
import 'package:latlong2/latlong.dart';

RoadReport zone(double lat, double lng, int radius) => RoadReport(
      id: '$lat,$lng',
      kind: 'theft',
      note: '',
      point: LatLng(lat, lng),
      confirmCount: 0,
      clearCount: 0,
      expiresAt: null,
      isMine: false,
      zoneRadiusM: radius,
    );

void main() {
  final zones = DangerZones([zone(0.3476, 32.5825, 300)]);

  test('a position inside the circle is flagged, one far away is not', () {
    expect(zones.containing(const LatLng(0.3480, 32.5826)), hasLength(1));
    expect(zones.containing(const LatLng(0.40, 32.60)), isEmpty);
  });

  test('a route that passes through the circle is flagged even between points',
      () {
    // Two far-apart points whose connecting line crosses the zone.
    const through = [LatLng(0.3476, 32.57), LatLng(0.3476, 32.595)];
    const around = [LatLng(0.36, 32.57), LatLng(0.36, 32.595)];
    expect(zones.alongRoute(through), hasLength(1));
    expect(zones.alongRoute(around), isEmpty);
  });

  test('non-zone reports are ignored', () {
    final pin = const RoadReport(
        id: 'x',
        kind: 'accident',
        note: '',
        point: LatLng(0, 0),
        confirmCount: 0,
        clearCount: 0,
        expiresAt: null,
        isMine: false);
    expect(DangerZones.onlyZones([pin, zone(0, 0, 200)]), hasLength(1));
  });
}
