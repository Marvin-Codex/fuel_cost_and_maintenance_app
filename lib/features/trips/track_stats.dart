import 'dart:math' as math;

import '../../models/gps_point.dart';

/// Speeds under this (km/h) count as stopped.
const double stoppedKmh = 2.0;

double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

/// Summary of a recorded trail; mirrors the backend's `track_stats`.
class TrackStats {
  const TrackStats({
    required this.pointCount,
    required this.distanceKm,
    required this.duration,
    required this.avgSpeedKmh,
    required this.movingSpeedKmh,
    required this.maxSpeedKmh,
    required this.moving,
    required this.stopped,
    this.startedAt,
    this.endedAt,
  });

  final int pointCount;
  final double distanceKm;
  final Duration duration;
  final double avgSpeedKmh;
  final double movingSpeedKmh;
  final double maxSpeedKmh;
  final Duration moving;
  final Duration stopped;
  final DateTime? startedAt;
  final DateTime? endedAt;

  /// [points] must be ordered by time (see [sortByTime]).
  factory TrackStats.compute(List<GpsPoint> points) {
    if (points.isEmpty) {
      return const TrackStats(
        pointCount: 0,
        distanceKm: 0,
        duration: Duration.zero,
        avgSpeedKmh: 0,
        movingSpeedKmh: 0,
        maxSpeedKmh: 0,
        moving: Duration.zero,
        stopped: Duration.zero,
      );
    }
    var meters = 0.0;
    var movingMs = 0;
    var stoppedMs = 0;
    var maxKmh = 0.0;
    var movingMeters = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final seg = haversineMeters(a.latitude, a.longitude, b.latitude, b.longitude);
      final ms = b.timestamp.difference(a.timestamp).inMilliseconds;
      meters += seg;
      if (ms > 0) {
        final kmh = seg / (ms / 1000) * 3.6;
        if (kmh > maxKmh) maxKmh = kmh;
        if (kmh >= stoppedKmh) {
          movingMs += ms;
          movingMeters += seg;
        } else {
          stoppedMs += ms;
        }
      }
    }
    for (final p in points) {
      final s = p.speedKmh;
      if (s != null && s > maxKmh) maxKmh = s;
    }
    final total = points.last.timestamp.difference(points.first.timestamp);
    final hours = total.inMilliseconds / 3600000;
    final movingHours = movingMs / 3600000;
    return TrackStats(
      pointCount: points.length,
      distanceKm: meters / 1000,
      duration: total,
      avgSpeedKmh: hours > 0 ? meters / 1000 / hours : 0,
      movingSpeedKmh: movingHours > 0 ? movingMeters / 1000 / movingHours : 0,
      maxSpeedKmh: maxKmh,
      moving: Duration(milliseconds: movingMs),
      stopped: Duration(milliseconds: stoppedMs),
      startedAt: points.first.timestamp,
      endedAt: points.last.timestamp,
    );
  }
}

List<GpsPoint> sortByTime(Iterable<GpsPoint> points) =>
    points.toList()..sort((a, b) => a.timestamp.compareTo(b.timestamp));

/// Index of the last point recorded at or before [offsetMs] after the first point.
int indexAtOffset(List<GpsPoint> points, double offsetMs) {
  if (points.isEmpty) return 0;
  final t0 = points.first.timestamp.millisecondsSinceEpoch;
  final target = t0 + offsetMs;
  var lo = 0;
  var hi = points.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) ~/ 2;
    if (points[mid].timestamp.millisecondsSinceEpoch <= target) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo;
}

/// Where the vehicle was at [offsetMs]: interpolated between the two neighbouring points.
({double lat, double lng}) positionAtOffset(List<GpsPoint> points, double offsetMs) {
  final i = indexAtOffset(points, offsetMs);
  final a = points[i];
  if (i >= points.length - 1) return (lat: a.latitude, lng: a.longitude);
  final b = points[i + 1];
  final t0 = points.first.timestamp.millisecondsSinceEpoch;
  final span = (b.timestamp.millisecondsSinceEpoch - a.timestamp.millisecondsSinceEpoch).toDouble();
  final f = span <= 0
      ? 0.0
      : ((t0 + offsetMs - a.timestamp.millisecondsSinceEpoch) / span).clamp(0.0, 1.0);
  return (
    lat: a.latitude + (b.latitude - a.latitude) * f,
    lng: a.longitude + (b.longitude - a.longitude) * f,
  );
}

/// Parses the `points` of `GET /api/v1/trips/{id}/track/`.
List<GpsPoint> parseTrackPoints(Object? raw) {
  double? num0(Object? v) => v == null ? null : double.tryParse(v.toString());
  final out = <GpsPoint>[];
  if (raw is! List) return out;
  for (final item in raw) {
    if (item is! Map) continue;
    final lat = num0(item['latitude']);
    final lng = num0(item['longitude']);
    final ts = DateTime.tryParse('${item['timestamp']}');
    if (lat == null || lng == null || ts == null) continue;
    out.add(GpsPoint(
      latitude: lat,
      longitude: lng,
      altitude: num0(item['altitude']),
      speedKmh: num0(item['speed_kmh']),
      heading: num0(item['heading']),
      timestamp: ts,
    ));
  }
  return sortByTime(out);
}
