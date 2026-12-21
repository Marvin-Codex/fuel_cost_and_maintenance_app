import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'package:fuel_cost_and_maintenance_app/database/app_database.dart';
import 'package:fuel_cost_and_maintenance_app/features/map/map_api.dart';
import 'package:fuel_cost_and_maintenance_app/features/map/map_cache.dart';
import 'package:fuel_cost_and_maintenance_app/services/api_service.dart';

/// Scriptable server: [online] false simulates no connection; [handler] answers when online.
class FakeApi extends ApiService {
  FakeApi();

  bool online = true;
  final calls = <String>[];
  http.Response Function(String method, String path, Object? body)? handler;

  @override
  Future<http.Response> request(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    calls.add('$method $path');
    if (!online) throw Exception('socket');
    return handler!(method, path, body);
  }
}

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> place(String id, double lat, double lng,
        {String category = 'fuel', String name = 'Place', String status = 'approved'}) =>
    {
      'id': id,
      'category': category,
      'category_name': category,
      'name': name,
      'latitude': lat,
      'longitude': lng,
      'status': status,
      'specializations': <String>[],
      'fuel_prices': <dynamic>[],
    };

Map<String, dynamic> report(String id, double lat, double lng, DateTime expires) => {
      'id': id,
      'kind': 'pothole',
      'latitude': lat,
      'longitude': lng,
      'expires_at': expires.toUtc().toIso8601String(),
    };

const kampala = LatLng(0.3476, 32.5825);

void main() {
  late AppDatabase db;
  late MapCache cache;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cache = MapCache(db);
  });
  tearDown(() => db.close());

  group('MapCache places', () {
    test('returns nearest first with distances, and respects the radius', () async {
      await cache.savePlaces([
        place('far', 0.3476, 32.60),
        place('near', 0.3476, 32.5830),
        place('outside', 1.0, 33.0),
      ], center: kampala, radiusM: 5000, authoritative: false);

      final got = await cache.placesNear(center: kampala, radiusM: 5000);
      expect(got.map((p) => p['id']), ['near', 'far']);
      expect(got.first['distance_m'], lessThan(100));
    });

    test('filters by category, text and ALL requested specialties', () async {
      final a = place('a', 0.3476, 32.5830, category: 'garage', name: 'Mukasa Motors')
        ..['specializations'] = ['tyres', 'brakes'];
      final b = place('b', 0.3477, 32.5831, category: 'fuel', name: 'Shell')
        ..['specializations'] = ['tyres'];
      await cache.savePlaces([a, b], center: kampala, radiusM: 5000, authoritative: false);

      Future<List<String>> ids({
        List<String> categories = const [],
        String query = '',
        List<String> specs = const [],
      }) async =>
          (await cache.placesNear(
                  center: kampala,
                  radiusM: 5000,
                  categories: categories,
                  query: query,
                  specializations: specs))
              .map((p) => p['id'] as String)
              .toList();

      expect(await ids(categories: ['garage']), ['a']);
      expect(await ids(query: 'shell'), ['b']);
      expect(await ids(specs: ['tyres']), unorderedEquals(['a', 'b']));
      expect(await ids(specs: ['tyres', 'brakes']), ['a']);
    });

    test('honours the limit', () async {
      await cache.savePlaces([
        for (var i = 0; i < 5; i++) place('p$i', 0.3476, 32.5825 + i * 0.001),
      ], center: kampala, radiusM: 5000, authoritative: false);
      expect(await cache.placesNear(center: kampala, radiusM: 5000, limit: 3), hasLength(3));
    });

    test('an authoritative save removes places the server no longer returns', () async {
      await cache.savePlaces([place('keep', 0.3476, 32.5830), place('gone', 0.3477, 32.5831)],
          center: kampala, radiusM: 5000, authoritative: false);
      await cache.savePlaces([place('keep', 0.3476, 32.5830)],
          center: kampala, radiusM: 5000, authoritative: true);
      final ids = (await cache.placesNear(center: kampala, radiusM: 5000)).map((p) => p['id']);
      expect(ids, ['keep']);
    });

    test('a non-authoritative save never deletes', () async {
      await cache.savePlaces([place('a', 0.3476, 32.5830)],
          center: kampala, radiusM: 5000, authoritative: false);
      await cache.savePlaces([place('b', 0.3477, 32.5831)],
          center: kampala, radiusM: 5000, authoritative: false);
      expect(await cache.placesNear(center: kampala, radiusM: 5000), hasLength(2));
    });

    test('an authoritative save leaves places outside its circle alone', () async {
      await cache.savePlaces([place('elsewhere', 1.0, 33.0)],
          center: const LatLng(1.0, 33.0), radiusM: 5000, authoritative: false);
      await cache.savePlaces([], center: kampala, radiusM: 5000, authoritative: true);
      expect(await cache.placesNear(center: const LatLng(1.0, 33.0), radiusM: 5000),
          hasLength(1));
    });
  });

  group('MapCache reports', () {
    test('expired reports are not returned', () async {
      final now = DateTime.now();
      await cache.saveReports([
        report('live', 0.3476, 32.5830, now.add(const Duration(hours: 1))),
        report('dead', 0.3477, 32.5831, now.subtract(const Duration(minutes: 1))),
      ], center: kampala, radiusM: 5000, authoritative: false);
      final got = await cache.reportsNear(center: kampala, radiusM: 5000);
      expect(got.map((r) => r['id']), ['live']);
    });
  });

  group('MapCache owner binding', () {
    test('switching account wipes cached rows and the outbox', () async {
      await cache.bindOwner('u1');
      await cache.savePlaces([place('a', 0.3476, 32.5830)],
          center: kampala, radiusM: 5000, authoritative: false);
      await cache.enqueue('flag', {'x': 1});

      await cache.bindOwner('u1'); // same user: untouched
      expect(await cache.outboxCount(), 1);
      expect(await cache.placesNear(center: kampala, radiusM: 5000), hasLength(1));

      await cache.bindOwner('u2'); // different user: everything gone
      expect(await cache.outboxCount(), 0);
      expect(await cache.placesNear(center: kampala, radiusM: 5000), isEmpty);
    });
  });

  group('MapCache outbox', () {
    test('keeps order and removes by id', () async {
      await cache.enqueue('report', {'n': 1});
      await cache.enqueue('vote', {'n': 2});
      final items = await cache.outbox();
      expect(items.map((i) => i.kind), ['report', 'vote']);
      await cache.remove(items.first.id);
      expect((await cache.outbox()).single.kind, 'vote');
    });

    test('drops an item after too many failed attempts', () async {
      await cache.enqueue('report', {});
      final id = (await cache.outbox()).single.id;
      var kept = true;
      for (var i = 0; i < 8; i++) {
        kept = await cache.markFailed(id, 'boom');
      }
      expect(kept, isFalse);
      expect(await cache.outboxCount(), 0);
    });
  });

  group('MapApi offline behaviour', () {
    late FakeApi fake;
    late MapApi api;

    setUp(() {
      fake = FakeApi();
      api = MapApi(fake, cache: cache);
    });

    test('online results are cached and served when the connection drops', () async {
      fake.handler = (m, path, b) => json({
            'results': [place('a', 0.3476, 32.5830, name: 'Cached Garage')]
          });
      final online = await api.nearby(lat: kampala.latitude, lng: kampala.longitude, radiusM: 5000);
      expect(online.single.name, 'Cached Garage');
      expect(api.offline.value, isFalse);

      fake.online = false;
      final offline = await api.nearby(lat: kampala.latitude, lng: kampala.longitude, radiusM: 5000);
      expect(offline.single.name, 'Cached Garage');
      expect(api.offline.value, isTrue);
    });

    test('a server error is NOT treated as offline', () async {
      fake.handler = (m, path, b) => json({'detail': 'boom'}, 500);
      expect(
        () => api.nearby(lat: kampala.latitude, lng: kampala.longitude, radiusM: 5000),
        throwsA(isA<MapApiException>()),
      );
    });

    test('a write made offline is queued, not lost, and not sent twice', () async {
      fake.online = false;
      String? message;
      api.onQueued = (m) => message = m;

      final sent = await api.createReport(kind: 'pothole', note: 'x', lat: 0.3, lng: 32.5);
      expect(sent, isFalse);
      expect(message, isNotNull);
      expect(api.pendingWrites.value, 1);

      // Still offline: flushing keeps it and counts no failed attempt.
      expect(await api.flushOutbox(), 0);
      expect((await cache.outbox()).single.attempts, 0);

      // Back online: delivered once, in a single request, then gone.
      fake.online = true;
      fake.calls.clear();
      fake.handler = (m, path, b) => json({'id': 'r1'}, 201);
      expect(await api.flushOutbox(), 1);
      expect(fake.calls, ['POST /api/v1/road-reports/']);
      expect(api.pendingWrites.value, 0);
    });

    test('createPlace offline returns null and queues it', () async {
      fake.online = false;
      final created = await api.createPlace({'name': 'N', 'category': 'fuel'});
      expect(created, isNull);
      expect(api.pendingWrites.value, 1);
    });

    test('a write rejected by the server is surfaced, not queued', () async {
      fake.handler = (m, path, b) => json({'detail': 'Too close to an existing report.'}, 400);
      await expectLater(
        api.createReport(kind: 'pothole', note: '', lat: 0, lng: 0),
        throwsA(isA<MapApiException>()),
      );
      expect(api.pendingWrites.value, 0);
    });

    test('flush drops permanently refused items and continues with the rest', () async {
      fake.online = false;
      await api.flag(targetType: 'place', targetId: '1', reason: 'spam');
      await api.voteReport('9', 'confirm');
      fake.online = true;
      fake.handler = (m, path, b) => path.contains('community-flags')
          ? json({'detail': 'You already flagged this.'}, 400)
          : json({}, 200);
      expect(await api.flushOutbox(), 1); // the vote went through
      expect(await cache.outboxCount(), 0); // the refused flag was dropped
    });

    test('flush stops and keeps items on 429 and on 401', () async {
      fake.online = false;
      await api.voteReport('1', 'confirm');
      await api.voteReport('2', 'confirm');
      fake.online = true;

      fake.handler = (m, path, b) => json({'detail': 'slow down'}, 429);
      expect(await api.flushOutbox(), 0);
      expect(await cache.outboxCount(), 2);

      fake.handler = (m, path, b) => json({'detail': 'auth'}, 401);
      expect(await api.flushOutbox(), 0);
      expect(await cache.outboxCount(), 2);
    });

    test('without a cache, offline errors are thrown as before', () async {
      final plain = MapApi(fake);
      fake.online = false;
      await expectLater(
        plain.createReport(kind: 'pothole', note: '', lat: 0, lng: 0),
        throwsA(isA<MapApiException>().having((e) => e.isOffline, 'isOffline', true)),
      );
    });
  });
}
