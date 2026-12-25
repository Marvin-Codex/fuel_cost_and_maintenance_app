import 'package:flutter_test/flutter_test.dart';

import 'package:fuel_cost_and_maintenance_app/features/trips/driving_insights.dart';
import 'package:fuel_cost_and_maintenance_app/features/trips/track_stats.dart';
import 'package:fuel_cost_and_maintenance_app/features/trips/trip_insights.dart';
import 'package:fuel_cost_and_maintenance_app/features/trips/trip_share_api.dart';
import 'package:fuel_cost_and_maintenance_app/features/tracking/tracker_models.dart';
import 'package:fuel_cost_and_maintenance_app/models/gps_point.dart';
import 'package:fuel_cost_and_maintenance_app/models/vehicle.dart';
import 'package:fuel_cost_and_maintenance_app/services/local_vehicle_store.dart';

GpsPoint _p(int sec, double lat, {double? speed}) => GpsPoint(
      latitude: lat,
      longitude: 32.6,
      speedKmh: speed,
      timestamp: DateTime.utc(2026, 12, 20, 8, 0, 0).add(Duration(seconds: sec)),
    );

void main() {
  // ~0.002 deg latitude is ~222 m; one point a minute.
  final pts = [for (var i = 0; i < 6; i++) _p(i * 60, 0.3 + i * 0.002)];

  test('stats: distance, duration and average speed', () {
    final s = TrackStats.compute(pts);
    expect(s.pointCount, 6);
    expect(s.distanceKm, closeTo(1.11, 0.02));
    expect(s.duration, const Duration(minutes: 5));
    expect(s.avgSpeedKmh, closeTo(13.3, 0.3));
    expect(s.stopped, Duration.zero);
  });

  test('stopped time is counted separately', () {
    final s = TrackStats.compute([_p(0, 0.3), _p(60, 0.3), _p(120, 0.302)]);
    expect(s.stopped, const Duration(minutes: 1));
    expect(s.moving, const Duration(minutes: 1));
  });

  test('empty and single point are safe', () {
    expect(TrackStats.compute(const []).pointCount, 0);
    expect(TrackStats.compute([_p(0, 0.3)]).avgSpeedKmh, 0);
  });

  test('indexAtOffset finds the last point at or before the time', () {
    expect(indexAtOffset(pts, 0), 0);
    expect(indexAtOffset(pts, 59999), 0);
    expect(indexAtOffset(pts, 60000), 1);
    expect(indexAtOffset(pts, 999999), 5);
  });

  test('positionAtOffset interpolates and clamps', () {
    final mid = positionAtOffset(pts, 30000);
    expect(mid.lat, closeTo(0.301, 1e-9));
    expect(positionAtOffset(pts, 1e9).lat, closeTo(0.31, 1e-9));
  });

  test('parseTrackPoints reads the API shape, skips bad rows, sorts by time', () {
    final out = parseTrackPoints([
      {'latitude': '0.302', 'longitude': '32.6', 'timestamp': '2026-12-20T08:02:00Z', 'speed_kmh': '30.50'},
      {'latitude': '0.300', 'longitude': '32.6', 'timestamp': '2026-12-20T08:00:00Z'},
      {'latitude': null, 'longitude': '32.6', 'timestamp': '2026-12-20T08:01:00Z'},
    ]);
    expect(out.length, 2);
    expect(out.first.latitude, 0.3);
    expect(out.last.speedKmh, 30.5);
  });

  test('GpsPoint.toJson respects the backend decimal limits', () {
    final j = GpsPoint(
      latitude: 0.12345678912,
      longitude: 32.98765432198,
      speedKmh: 33.33333,
      heading: 359.96,
      timestamp: DateTime.utc(2026, 12, 20),
    ).toJson();
    expect(j['latitude'], 0.123457);
    expect(j['longitude'], 32.987654);
    expect(j['speed_kmh'], 33.33);
    expect(j['heading'], 0.0);
  });

  test('TripInsights parses the API shape and skips bad events', () {
    final ins = TripInsights.tryParse({
      'score': 82,
      'harsh_braking': 1,
      'harsh_acceleration': 0,
      'speeding': 0,
      'idle_seconds': 150,
      'idle_stops': 1,
      'events': [
        {
          'type': 'harsh_braking',
          'timestamp': '2026-12-20T08:04:00Z',
          'offset_seconds': 240.0,
          'latitude': 0.308,
          'longitude': 32.608,
          'value': -3.4,
        },
        {'type': 'idle', 'offset_seconds': 1},
      ],
    })!;
    expect(ins.score, 82);
    expect(ins.events.length, 1);
    expect(ins.events.first.label, 'Harsh braking');
    expect(ins.events.first.offsetSeconds, 240.0);
    expect(TripInsights.tryParse(null), isNull);
  });

  group('computeInsights (same cases as backend/trips/test_insights.py)', () {
    final t0 = DateTime.utc(2026, 12, 20, 8);
    Fix f(int s, [double lat = 0.3, double? v]) =>
        Fix(lat, 32.6, t0.add(Duration(seconds: s)), v);

    test('harsh braking and acceleration', () {
      final r = computeInsights(
          [f(0, 0.3, 0), f(2, 0.3, 36), f(10, 0.3, 36), f(12, 0.3, 0)],
          distanceKm: 0.5);
      expect(r.harshAcceleration, 1);
      expect(r.harshBraking, 1);
      expect(r.events[1].offsetSeconds, 12.0);
    });

    test('gentle, sparse and glitchy data is not flagged', () {
      expect(computeInsights([f(0, 0.3, 0), f(5, 0.3, 18), f(10, 0.3, 36)]).events, isEmpty);
      expect(computeInsights([f(0, 0.3, 0), f(60, 0.3, 90)]).harshAcceleration, 0);
      expect(computeInsights([f(0, 0.3, 0), f(1, 0.3, 200)]).harshAcceleration, 0);
    });

    test('one manoeuvre is one event', () {
      final r = computeInsights(
          [f(0, 0.3, 60), f(1, 0.3, 48), f(2, 0.3, 36), f(3, 0.3, 24)]);
      expect(r.harshBraking, 1);
    });

    test('speeding run keeps its peak and duration', () {
      final r = computeInsights(
          [f(0, 0.3, 90), f(5, 0.3, 105), f(10, 0.3, 112), f(15, 0.3, 95)]);
      expect(r.speeding, 1);
      expect(r.events.first.speedKmh, 112.0);
      expect(r.events.first.durationSeconds, 5);
    });

    test('idle needs two minutes', () {
      expect(computeInsights([f(0), f(60), f(90, 0.302)]).idleSeconds, 0);
      final r = computeInsights([f(0), f(100), f(200), f(260, 0.302)]);
      expect(r.idleStops, 1);
      expect(r.idleSeconds, 200);
    });

    test('score', () {
      expect(computeInsights([f(0, 0.3, 0), f(10, 0.3, 20)], distanceKm: 5).score, 100);
      expect(
          computeInsights([f(0, 0.3, 0), f(2, 0.3, 36), f(4, 0.3, 0)], distanceKm: 5)
              .score!,
          lessThan(100));
      expect(computeInsights([f(0), f(5)], distanceKm: 0.05).score, isNull);
    });
  });

  test('TripFuel parses measured and estimated values', () {
    final f = TripFuel.tryParse({
      'basis': 'estimated',
      'liters': 4.2,
      'l_per_100km': '10.5',
      'km_per_l': 9.52,
      'cost': null,
      'baseline_source': 'refills',
      'vs_baseline_percent': null,
    })!;
    expect(f.hasValue, isTrue);
    expect(f.estimated, isTrue);
    expect(f.lPer100Km, 10.5);
    expect(f.cost, isNull);
    expect(TripFuel.tryParse({'basis': null})!.hasValue, isFalse);
  });

  test('TripShare parses the API shape; the url only exists on creation', () {
    final created = TripShare.tryParse({
      'id': 'abc',
      'expires_at': '2026-12-24T08:00:00Z',
      'active': true,
      'view_count': 2,
      'url': 'https://x/shared/trip/T',
    })!;
    expect(created.url, 'https://x/shared/trip/T');
    expect(created.viewCount, 2);
    final listed = TripShare.tryParse(
        {'id': 'abc', 'expires_at': '2026-12-24T08:00:00Z', 'active': false})!;
    expect(listed.url, isNull);
    expect(listed.active, isFalse);
    expect(TripShare.tryParse({'id': 1}), isNull);
  });

  group('number plates', () {
    const base = Vehicle(
      id: 'v1',
      name: 'Hilux',
      type: VehicleType.pickup,
      manufacturer: 'Toyota',
      model: 'Hilux',
      year: 2024,
      engine: '2.8L',
      fuelType: 'diesel',
      tankCapacityLitres: 80,
      referenceConsumption: 9.5,
    );

    test('label shows the plate when there is one', () {
      expect(base.label, 'Hilux');
      expect(base.copyWith(licensePlate: 'UAA 001A').label, 'Hilux · UAA 001A');
    });

    test('copyWith keeps the plate when only activity changes', () {
      final v = base.copyWith(licensePlate: 'UAA 001A').copyWith(isActive: false);
      expect(v.licensePlate, 'UAA 001A');
      expect(v.isActive, isFalse);
    });

    test('normalizePlate trims, upper-cases, limits to 20, and empties to null', () {
      expect(LocalVehicleStore.normalizePlate('  uaa 001a '), 'UAA 001A');
      expect(LocalVehicleStore.normalizePlate('   '), isNull);
      expect(LocalVehicleStore.normalizePlate(null), isNull);
      expect(LocalVehicleStore.normalizePlate('A' * 30)!.length, 20);
    });

    test('tracker title includes the plate', () {
      final t = Tracker.fromJson({
        'id': '1',
        'name': 'GT06',
        'vehicle_name': 'Hilux',
        'vehicle_plate': 'UAA 001A',
      });
      expect(t.title, 'Hilux · UAA 001A');
    });
  });
}
