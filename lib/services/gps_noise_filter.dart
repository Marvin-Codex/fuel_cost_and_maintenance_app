import 'package:latlong2/latlong.dart';

/// One raw location fix, reduced to what the filter needs.
class GpsFix {
  const GpsFix({
    required this.point,
    required this.time,
    this.accuracyM,
    this.speedMps,
  });

  final LatLng point;
  final DateTime time;

  /// Horizontal accuracy radius in metres (null/0 = unknown).
  final double? accuracyM;

  /// Ground speed in m/s (null/negative = unknown).
  final double? speedMps;

  double? get _acc => (accuracyM == null || accuracyM! <= 0 || !accuracyM!.isFinite) ? null : accuracyM;
  double? get _speed => (speedMps == null || speedMps! < 0 || !speedMps!.isFinite) ? null : speedMps;
}

enum GpsVerdict {
  /// Keep this fix.
  accept,

  /// Still waiting for a trustworthy starting position.
  warmingUp,

  /// Too inaccurate to use.
  poorAccuracy,

  /// Implausible jump from the last good position (bad fix).
  jump,

  /// Standing still: the fix is just drift around the same spot.
  drift,
}

/// Cleans the raw GPS stream of a trip.
///
/// Phones often start with a wrong first fix (a cached or cell-tower position) that is then
/// corrected within seconds. Recording it as the start makes the trip "move" from a place the
/// car never was, even while parked. This filter:
///  * ignores fixes with poor accuracy,
///  * waits for two consecutive fixes that agree before the trip's start is fixed (or that
///    agree with the reported speed when already moving), dropping the earlier wrong ones,
///  * rejects fixes that imply an impossible speed from the last good position, and only
///    accepts a "new place" when three fixes in a row agree (e.g. after a long tunnel),
///  * ignores drift while stationary.
class GpsNoiseFilter {
  GpsNoiseFilter({
    this.maxWarmupAccuracyM = 40,
    this.maxAccuracyM = 65,
    this.maxSpeedMps = 70, // 252 km/h
    this.agreeRadiusM = 15,
    this.stationarySpeedMps = 0.8,
    this.maxWarmupFixes = 8,
  });

  final double maxWarmupAccuracyM;
  final double maxAccuracyM;
  final double maxSpeedMps;
  final double agreeRadiusM;
  final double stationarySpeedMps;
  final int maxWarmupFixes;

  static const _distance = Distance();

  GpsFix? _anchor; // last accepted fix
  GpsFix? _candidate; // warm-up: last decent fix awaiting confirmation
  int _warmupSeen = 0;
  final List<GpsFix> _outliers = []; // consecutive rejected "jumps"

  bool get started => _anchor != null;

  void reset() {
    _anchor = null;
    _candidate = null;
    _warmupSeen = 0;
    _outliers.clear();
  }

  double _meters(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

  /// Whether [b] is consistent with [a]: close together, or the gap matches the reported speed.
  bool _agree(GpsFix a, GpsFix b) {
    final d = _meters(a.point, b.point);
    final radius = [agreeRadiusM, a._acc ?? 0, b._acc ?? 0].reduce((x, y) => x > y ? x : y);
    if (d <= radius) return true;
    final dt = b.time.difference(a.time).inMilliseconds / 1000.0;
    final speed = b._speed;
    if (dt > 0.5 && speed != null && speed > 3) {
      final implied = d / dt;
      return (implied - speed).abs() <= (speed * 0.5 > 3 ? speed * 0.5 : 3);
    }
    return false;
  }

  /// Decides what to do with [fix]. On [GpsVerdict.accept] the fix is part of the trail.
  GpsVerdict add(GpsFix fix) {
    final anchor = _anchor;
    if (anchor == null) return _warmup(fix);

    final acc = fix._acc;
    if (acc != null && acc > maxAccuracyM) return GpsVerdict.poorAccuracy;

    final d = _meters(anchor.point, fix.point);
    final dt = fix.time.difference(anchor.time).inMilliseconds / 1000.0;
    final reported = fix._speed;

    // Impossible speed, or a big leap the car's own speed does not explain.
    final implied = dt > 0.5 ? d / dt : (d > 50 ? double.infinity : 0.0);
    final leap = implied > maxSpeedMps ||
        (d > 150 && implied > 2.5 * ((reported ?? 0) > 8 ? reported! : 8));
    if (leap) {
      _outliers.add(fix);
      if (_outliers.length > 3) _outliers.removeAt(0);
      if (_outliers.length == 3 &&
          _agree(_outliers[0], _outliers[1]) &&
          _agree(_outliers[1], _outliers[2])) {
        // Three fixes in a row agree on the new place: it is real. Accept it.
        _outliers.clear();
        _anchor = fix;
        return GpsVerdict.accept;
      }
      return GpsVerdict.jump;
    }
    _outliers.clear();

    // Standing still: ignore wobble inside the uncertainty circle.
    final still = (reported ?? double.infinity) < stationarySpeedMps ||
        (reported == null && d < 12);
    final wobble = [12.0, anchor._acc ?? 0, acc ?? 0].reduce((x, y) => x > y ? x : y);
    if (still && d < wobble) return GpsVerdict.drift;

    _anchor = fix;
    return GpsVerdict.accept;
  }

  GpsVerdict _warmup(GpsFix fix) {
    _warmupSeen++;
    final acc = fix._acc;
    final decent = acc == null || acc <= maxWarmupAccuracyM;
    final tooLate = _warmupSeen > maxWarmupFixes;
    if (!decent && !(tooLate && (acc ?? 0) <= maxAccuracyM)) return GpsVerdict.poorAccuracy;

    final candidate = _candidate;
    if (candidate != null && _agree(candidate, fix)) {
      _anchor = fix;
      _candidate = null;
      return GpsVerdict.accept;
    }
    if (tooLate) {
      // Never got two that agree (e.g. poor sky view): settle for the latest decent fix.
      _anchor = fix;
      _candidate = null;
      return GpsVerdict.accept;
    }
    _candidate = fix; // the earlier one is dropped: it was probably the wrong one
    return GpsVerdict.warmingUp;
  }
}
