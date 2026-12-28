import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'map_api.dart';
import 'map_models.dart';

/// Reported danger zones (theft hotspots, unsafe areas...) as circles on the map, and the
/// checks the app uses to warn people about them.
class DangerZones {
  const DangerZones(this.zones);
  final List<RoadReport> zones;

  static const empty = DangerZones([]);

  static List<RoadReport> onlyZones(Iterable<RoadReport> reports) =>
      [for (final r in reports) if (r.zoneRadiusM != null) r];

  /// Zones within [slackM] of the position (the zone's own radius plus a small margin).
  List<RoadReport> containing(LatLng p, {double slackM = 50}) => [
        for (final z in zones)
          if (_metres(p, z.point) <= z.zoneRadiusM! + slackM) z
      ];

  /// Zones a route passes through: any stretch of the line within a zone's radius.
  List<RoadReport> alongRoute(List<LatLng> route, {double slackM = 50}) {
    if (route.isEmpty) return const [];
    return [
      for (final z in zones)
        if (_distanceToPath(z.point, route) <= z.zoneRadiusM! + slackM) z
    ];
  }

  /// Loads active zones around the points (spaced along a route, or just the one position).
  /// Failures are swallowed: a warning is a bonus, never a reason to block a trip.
  /// Kinds drawn as zones; asking only for these keeps pins out of the 100-report limit.
  static const kinds = {'theft', 'robbery', 'unsafe', 'suspicious'};

  /// Zones come from the offline cache when there is no connection. They keep the expiry the
  /// server gave them and only get a later one when the phone syncs again.
  static Future<DangerZones> load(MapApi api, List<LatLng> around,
      {double radiusM = 15000}) async {
    final seen = <String, RoadReport>{};
    for (final p in around) {
      try {
        final found = await api.reportsNearby(
            lat: p.latitude, lng: p.longitude, radiusM: radiusM, kinds: kinds);
        for (final r in onlyZones(found)) {
          seen[r.id] = r;
        }
      } catch (_) {}
    }
    return DangerZones(seen.values.toList());
  }

  /// Up to [count] points spread evenly along a route.
  static List<LatLng> sample(List<LatLng> route, {int count = 5}) {
    if (route.length <= count) return route;
    return [
      for (var i = 0; i < count; i++)
        route[(i * (route.length - 1) / (count - 1)).round()]
    ];
  }

  static double _metres(LatLng a, LatLng b) =>
      const Distance().as(LengthUnit.Meter, a, b);

  /// Shortest distance from [p] to the polyline, using a local flat approximation (good to
  /// a few metres over the few hundred metres that matter here).
  static double _distanceToPath(LatLng p, List<LatLng> path) {
    final kx = 111320 * math.cos(p.latitudeInRad);
    const ky = 110540.0;
    double px(LatLng q) => (q.longitude - p.longitude) * kx;
    double py(LatLng q) => (q.latitude - p.latitude) * ky;
    var best = double.infinity;
    if (path.length == 1) return math.sqrt(px(path[0]) * px(path[0]) + py(path[0]) * py(path[0]));
    for (var i = 0; i < path.length - 1; i++) {
      final ax = px(path[i]), ay = py(path[i]);
      final bx = px(path[i + 1]), by = py(path[i + 1]);
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : ((-ax * dx - ay * dy) / len2).clamp(0.0, 1.0);
      final cx = ax + t * dx, cy = ay + t * dy;
      best = math.min(best, math.sqrt(cx * cx + cy * cy));
    }
    return best;
  }
}
