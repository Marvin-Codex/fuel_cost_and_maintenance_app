/// Driving insights computed by the backend (`insights` in `GET /api/v1/trips/{id}/track/`).
class TripEvent {
  const TripEvent({
    required this.type,
    required this.offsetSeconds,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.value,
    this.speedKmh,
    this.durationSeconds,
  });

  /// harsh_braking | harsh_acceleration | speeding | idle
  final String type;
  final double offsetSeconds;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double? value;
  final double? speedKmh;
  final int? durationSeconds;

  String get label => switch (type) {
        'harsh_braking' => 'Harsh braking',
        'harsh_acceleration' => 'Harsh acceleration',
        'speeding' => 'Speeding',
        'idle' => 'Idling',
        _ => type,
      };

  static TripEvent? tryParse(Object? raw) {
    if (raw is! Map) return null;
    double? n(Object? v) => v == null ? null : double.tryParse(v.toString());
    final lat = n(raw['latitude']);
    final lng = n(raw['longitude']);
    final off = n(raw['offset_seconds']);
    final ts = DateTime.tryParse('${raw['timestamp']}');
    if (lat == null || lng == null || off == null || ts == null) return null;
    return TripEvent(
      type: '${raw['type']}',
      offsetSeconds: off,
      timestamp: ts,
      latitude: lat,
      longitude: lng,
      value: n(raw['value']),
      speedKmh: n(raw['speed_kmh']),
      durationSeconds: n(raw['duration_seconds'])?.round(),
    );
  }
}

class TripInsights {
  const TripInsights({
    required this.events,
    required this.harshBraking,
    required this.harshAcceleration,
    required this.speeding,
    required this.idleSeconds,
    required this.idleStops,
    this.score,
  });

  final List<TripEvent> events;
  final int harshBraking;
  final int harshAcceleration;
  final int speeding;
  final int idleSeconds;
  final int idleStops;
  final int? score;

  static TripInsights? tryParse(Object? raw) {
    if (raw is! Map) return null;
    int i(Object? v) => int.tryParse('${v ?? 0}') ?? 0;
    final events = <TripEvent>[];
    final list = raw['events'];
    if (list is List) {
      for (final e in list) {
        final ev = TripEvent.tryParse(e);
        if (ev != null) events.add(ev);
      }
    }
    return TripInsights(
      events: events,
      harshBraking: i(raw['harsh_braking']),
      harshAcceleration: i(raw['harsh_acceleration']),
      speeding: i(raw['speeding']),
      idleSeconds: i(raw['idle_seconds']),
      idleStops: i(raw['idle_stops']),
      score: raw['score'] == null ? null : i(raw['score']),
    );
  }
}

/// Fuel efficiency of a trip (`fuel` in `GET /api/v1/trips/{id}/track/`).
/// [basis] is 'measured' when the trip recorded its fuel, 'estimated' when derived from the
/// vehicle's own baseline; it is null when there is nothing to base a number on.
class TripFuel {
  const TripFuel({
    required this.basis,
    this.liters,
    this.lPer100Km,
    this.kmPerL,
    this.cost,
    this.baselineLPer100Km,
    this.baselineSource,
    this.vsBaselinePercent,
  });

  final String? basis;
  final double? liters;
  final double? lPer100Km;
  final double? kmPerL;
  final double? cost;
  final double? baselineLPer100Km;
  final String? baselineSource;
  final double? vsBaselinePercent;

  bool get hasValue => liters != null && lPer100Km != null;
  bool get estimated => basis == 'estimated';

  static TripFuel? tryParse(Object? raw) {
    if (raw is! Map) return null;
    double? n(Object? v) => v == null ? null : double.tryParse(v.toString());
    return TripFuel(
      basis: raw['basis'] as String?,
      liters: n(raw['liters']),
      lPer100Km: n(raw['l_per_100km']),
      kmPerL: n(raw['km_per_l']),
      cost: n(raw['cost']),
      baselineLPer100Km: n(raw['baseline_l_per_100km']),
      baselineSource: raw['baseline_source'] as String?,
      vsBaselinePercent: n(raw['vs_baseline_percent']),
    );
  }
}
