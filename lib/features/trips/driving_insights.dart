import '../../models/gps_point.dart';
import 'track_stats.dart' show haversineMeters;
import 'trip_insights.dart';

// Live driving insights (an in-progress trip, a live tracker). Same rules and thresholds as
// backend/trips/insights.py, which is what saved trips show; keep the two in step.
const double harshAccelMs2 = 2.8;
const double harshBrakeMs2 = -3.0;
const double maxPlausibleMs2 = 10.0;
const double speedingKmh = 100.0;
const int idleMinSeconds = 120;
const double _minDt = 0.5;
const double _maxDt = 10.0;
const double _mergeWithinS = 3.0;
const double _stoppedKmh = 2.0;

/// One position fix, whatever its source (phone GPS, tracker).
class Fix {
  const Fix(this.lat, this.lng, this.time, [this.speedKmh]);
  final double lat;
  final double lng;
  final DateTime time;
  final double? speedKmh;

  factory Fix.fromGps(GpsPoint p) =>
      Fix(p.latitude, p.longitude, p.timestamp, p.speedKmh);
}

double pathDistanceKm(List<Fix> fixes) {
  var m = 0.0;
  for (var i = 1; i < fixes.length; i++) {
    m += haversineMeters(
        fixes[i - 1].lat, fixes[i - 1].lng, fixes[i].lat, fixes[i].lng);
  }
  return m / 1000;
}

double _round(double v, int d) => double.parse(v.toStringAsFixed(d));

TripInsights computeInsights(List<Fix> fixes, {double? distanceKm}) {
  const empty = TripInsights(
    events: [],
    harshBraking: 0,
    harshAcceleration: 0,
    speeding: 0,
    idleSeconds: 0,
    idleStops: 0,
  );
  if (fixes.length < 2) return empty;
  final start = fixes.first.time;

  double? seconds(int a, int b) =>
      fixes[b].time.difference(fixes[a].time).inMilliseconds / 1000;

  final speeds = <double?>[];
  for (var i = 0; i < fixes.length; i++) {
    final reported = fixes[i].speedKmh;
    if (reported != null) {
      speeds.add(reported);
    } else if (i == 0) {
      speeds.add(0.0);
    } else {
      final dt = seconds(i - 1, i)!;
      speeds.add(dt > 0
          ? haversineMeters(fixes[i - 1].lat, fixes[i - 1].lng, fixes[i].lat,
                  fixes[i].lng) /
              dt *
              3.6
          : null);
    }
  }

  TripEvent event(String type, Fix f,
          {double? value, double? speed, int? duration}) =>
      TripEvent(
        type: type,
        timestamp: f.time,
        offsetSeconds:
            (f.time.difference(start).inMilliseconds / 100).round() / 10,
        latitude: f.lat,
        longitude: f.lng,
        value: value,
        speedKmh: speed,
        durationSeconds: duration,
      );

  final events = <TripEvent>[];

  // Harsh braking / acceleration.
  for (var i = 1; i < fixes.length; i++) {
    final v1 = speeds[i - 1];
    final v2 = speeds[i];
    final dt = seconds(i - 1, i)!;
    if (v1 == null || v2 == null || dt < _minDt || dt > _maxDt) continue;
    final a = (v2 - v1) / 3.6 / dt;
    if (a.abs() > maxPlausibleMs2) continue;
    final type = a >= harshAccelMs2
        ? 'harsh_acceleration'
        : a <= harshBrakeMs2
            ? 'harsh_braking'
            : null;
    if (type == null) continue;
    final e = event(type, fixes[i], value: _round(a, 2), speed: _round(v2, 1));
    final last = events.lastIndexWhere((x) => x.type == type);
    if (last >= 0 &&
        e.timestamp.difference(events[last].timestamp).inMilliseconds / 1000 <=
            _mergeWithinS) {
      if (e.value!.abs() > events[last].value!.abs()) events[last] = e;
      continue;
    }
    events.add(e);
  }

  // Speeding: each continuous run above the limit is one event.
  Fix? first, lastFix, at;
  var peak = 0.0;
  void closeRun() {
    if (first == null) return;
    events.add(event('speeding', at!,
        speed: _round(peak, 1),
        duration: lastFix!.time.difference(first!.time).inSeconds));
    first = null;
  }

  for (var i = 0; i < fixes.length; i++) {
    final v = speeds[i];
    if (v != null && v > speedingKmh) {
      if (first == null) {
        first = fixes[i];
        at = fixes[i];
        peak = v;
      } else if (v > peak) {
        peak = v;
        at = fixes[i];
      }
      lastFix = fixes[i];
    } else {
      closeRun();
    }
  }
  closeRun();

  // Idling: stationary stretches of at least idleMinSeconds.
  var idleTotal = 0.0;
  var idleStops = 0;
  int? firstIdx;
  void closeIdle(int endIdx) {
    final secs = seconds(firstIdx!, endIdx)!;
    if (secs >= idleMinSeconds) {
      idleTotal += secs;
      idleStops += 1;
      events.add(event('idle', fixes[firstIdx], duration: secs.floor()));
    }
  }

  for (var i = 1; i < fixes.length; i++) {
    final dt = seconds(i - 1, i)!;
    final kmh = dt > 0
        ? haversineMeters(fixes[i - 1].lat, fixes[i - 1].lng, fixes[i].lat,
                fixes[i].lng) /
            dt *
            3.6
        : 0.0;
    if (kmh < _stoppedKmh) {
      firstIdx ??= i - 1;
    } else if (firstIdx != null) {
      closeIdle(i - 1);
      firstIdx = null;
    }
  }
  if (firstIdx != null) closeIdle(fixes.length - 1);

  events.sort((a, b) => a.timestamp.compareTo(b.timestamp));
  int count(String t) => events.where((e) => e.type == t).length;
  final braking = count('harsh_braking');
  final accel = count('harsh_acceleration');
  final speedingCount = count('speeding');
  int? score;
  if (distanceKm != null && distanceKm >= 0.2) {
    final weighted = 3 * braking + 2 * accel + 2 * speedingCount;
    final per10 = weighted / (distanceKm / 10 < 1 ? 1 : distanceKm / 10);
    score = (100 - 10 * per10).round().clamp(0, 100).toInt();
  }
  return TripInsights(
    events: events,
    harshBraking: braking,
    harshAcceleration: accel,
    speeding: speedingCount,
    idleSeconds: idleTotal.floor(),
    idleStops: idleStops,
    score: score,
  );
}
