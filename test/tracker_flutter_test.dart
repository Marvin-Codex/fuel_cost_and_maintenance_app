import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:fuel_cost_and_maintenance_app/features/map/map_api.dart';
import 'package:fuel_cost_and_maintenance_app/features/tracking/tracker_api.dart';
import 'package:fuel_cost_and_maintenance_app/features/tracking/tracker_models.dart';
import 'package:fuel_cost_and_maintenance_app/features/tracking/tracker_position_source.dart';
import 'package:fuel_cost_and_maintenance_app/services/api_service.dart';

class _Api extends ApiService {
  _Api(this.reply);
  final http.Response Function(String path, Map<String, String>? query) reply;
  final queries = <Map<String, String>?>[];

  @override
  Future<http.Response> request(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    queries.add(query);
    return reply(path, query);
  }
}

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json'});

void main() {
  group('Tracker models', () {
    test('parses a moving tracker with a fix', () {
      final t = Tracker.fromJson({
        'id': 't1',
        'name': 'Hilux tracker',
        'identifier': '3563',
        'vehicle': 'v1',
        'vehicle_name': 'Hilux',
        'state': 'moving',
        'last': {
          'latitude': 0.3476,
          'longitude': 32.5825,
          'speed_kmh': 42.4,
          'ignition': true,
          'observed_at': '2026-12-22T10:00:00Z',
        },
      });
      expect(t.title, 'Hilux');
      expect(t.state, TrackerState.moving);
      expect(t.last!.speedKmh, 42.4);
      expect(t.last!.ignition, isTrue);
    });

    test('a tracker that never reported has no fix and reads offline', () {
      final t = Tracker.fromJson({
        'id': 't2',
        'name': 'Spare',
        'identifier': '9999',
        'state': 'weird',
        'last': null
      });
      expect(t.last, isNull);
      expect(t.state, TrackerState.offline);
      expect(t.title, 'Spare');
    });
  });

  group('TrackerApi', () {
    test('history asks for the vehicle and a UTC window', () async {
      final api = _Api((path, q) => _json({
            'positions': [
              {
                'latitude': 0.1,
                'longitude': 32.1,
                'observed_at': '2026-12-22T10:00:00Z'
              },
              {
                'latitude': 'bad',
                'longitude': 32.1,
                'observed_at': '2026-12-22T10:00:05Z'
              },
            ]
          }));
      final from = DateTime.utc(2026, 12, 22, 9);
      final pts = await TrackerApi(MapApi(api)).history('v1', from: from);
      expect(api.queries.single!['vehicle'], 'v1');
      expect(api.queries.single!['from'], from.toIso8601String());
      expect(pts, hasLength(1)); // the malformed row is skipped
    });
  });

  group('TrackerPositionSource', () {
    test('delivers each position once, oldest first, with speed in m/s',
        () async {
      var call = 0;
      final api = _Api((path, q) {
        call++;
        // Every poll returns the same history plus (from the second poll) one newer point.
        return _json({
          'positions': [
            {
              'latitude': 0.1,
              'longitude': 32.1,
              'speed_kmh': 36.0,
              'observed_at': '2026-12-22T10:00:10Z'
            },
            if (call > 1)
              {
                'latitude': 0.2,
                'longitude': 32.2,
                'speed_kmh': 0.0,
                'observed_at': '2026-12-22T10:00:20Z'
              },
          ]
        });
      });
      final source = TrackerPositionSource(
        TrackerApi(MapApi(api)),
        'v1',
        since: DateTime.utc(2026, 12, 22, 10),
      );
      final got = <double>[];
      final speeds = <double>[];
      final sub = source.stream.listen((p) {
        got.add(p.latitude);
        speeds.add(p.speed);
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(got, [0.1]);
      expect(speeds.single, closeTo(10.0, 0.001)); // 36 km/h = 10 m/s
      await sub.cancel();
    });
  });
}
