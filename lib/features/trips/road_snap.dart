import 'package:latlong2/latlong.dart';

import '../../models/gps_point.dart';
import '../../services/api_service.dart';

/// Two consecutive trail points further apart than this left a hole in the trail.
const double sparseGapMeters = 300;

/// A stretch of the trail where GPS points are too far apart to show the road taken.
class TrailGap {
  const TrailGap(this.fromIndex, this.toIndex, this.straightMeters);
  final int fromIndex;
  final int toIndex;
  final double straightMeters;
}

/// A gap that was redrawn along real roads (display only: stored points and the trip's
/// recorded distance are never changed).
class SnappedGap {
  const SnappedGap({
    required this.gap,
    required this.path,
    required this.roadMeters,
    required this.from,
    required this.to,
  });
  final TrailGap gap;
  final List<LatLng> path;
  final double roadMeters;
  final DateTime from;
  final DateTime to;
}

const _distance = Distance();

/// Only the sparse stretches: consecutive points more than [maxMeters] apart.
List<TrailGap> findTrailGaps(List<GpsPoint> points,
    {double maxMeters = sparseGapMeters}) {
  final gaps = <TrailGap>[];
  for (var i = 1; i < points.length; i++) {
    final m = _distance(
      LatLng(points[i - 1].latitude, points[i - 1].longitude),
      LatLng(points[i].latitude, points[i].longitude),
    );
    if (m > maxMeters) gaps.add(TrailGap(i - 1, i, m));
  }
  return gaps;
}

/// Routes one gap along roads. Null when routing is unavailable, falls back to a straight
/// line, or returns something implausible (a road path far longer than the straight gap).
Future<SnappedGap?> snapGap(ApiService api, List<GpsPoint> points, TrailGap gap) async {
  final a = points[gap.fromIndex];
  final b = points[gap.toIndex];
  final coordinates =
      '${a.longitude.toStringAsFixed(6)},${a.latitude.toStringAsFixed(6)};'
      '${b.longitude.toStringAsFixed(6)},${b.latitude.toStringAsFixed(6)}';
  try {
    final data = await api.planRoute(coordinates, alternatives: false);
    if (data == null || data['fallback'] == true) return null;
    final routes = (data['routes'] as List?) ?? const [];
    if (routes.isEmpty) return null;
    final route = routes.first as Map<String, dynamic>;
    final coords =
        (((route['geometry'] as Map?)?['coordinates']) as List?) ?? const [];
    final path = [
      for (final c in coords)
        LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];
    final road = (route['distance'] as num?)?.toDouble() ?? 0;
    if (path.length < 2 || road <= 0) return null;
    if (road > gap.straightMeters * 2.5 + 200) return null; // took a wild detour: don't trust
    return SnappedGap(
      gap: gap,
      path: path,
      roadMeters: road,
      from: a.timestamp,
      to: b.timestamp,
    );
  } catch (_) {
    return null;
  }
}

/// Snaps up to [limit] of the largest gaps (keeps the number of routing calls small).
Future<List<SnappedGap>> snapTrailGaps(ApiService api, List<GpsPoint> points,
    {int limit = 12}) async {
  final gaps = findTrailGaps(points)
    ..sort((a, b) => b.straightMeters.compareTo(a.straightMeters));
  final out = <SnappedGap>[];
  for (final gap in gaps.take(limit)) {
    final snapped = await snapGap(api, points, gap);
    if (snapped != null) out.add(snapped);
  }
  out.sort((a, b) => a.gap.fromIndex.compareTo(b.gap.fromIndex));
  return out;
}
