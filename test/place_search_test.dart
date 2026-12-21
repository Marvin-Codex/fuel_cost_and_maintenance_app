import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:fuel_cost_and_maintenance_app/features/map/map_api.dart';
import 'package:fuel_cost_and_maintenance_app/features/map/map_models.dart';
import 'package:fuel_cost_and_maintenance_app/services/api_service.dart';

class _Api extends ApiService {
  _Api(this.reply);
  final http.Response Function() reply;
  String? lastPath;
  Map<String, String>? lastQuery;

  @override
  Future<http.Response> request(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    lastPath = path;
    lastQuery = query;
    return reply();
  }
}

void main() {
  group('PlaceHit', () {
    test('community places keep just their name as the field text', () {
      final hit = PlaceHit.tryParse({
        'source': 'community',
        'primary': 'Shell Ntinda',
        'secondary': 'Ntinda Rd',
        'kind': 'Fuel station',
        'lat': 0.3476,
        'lng': 32.6168,
      })!;
      expect(hit.isCommunity, isTrue);
      expect(hit.shortLabel, 'Shell Ntinda');
    });

    test('OSM hits add their first area segment', () {
      final hit = PlaceHit.tryParse({
        'source': 'osm',
        'primary': 'Entebbe',
        'secondary': 'Wakiso · Uganda',
        'kind': 'Town',
        'lat': 0.05,
        'lng': 32.46,
      })!;
      expect(hit.isCommunity, isFalse);
      expect(hit.shortLabel, 'Entebbe, Wakiso');
    });

    test('rows without a name or coordinates are rejected', () {
      expect(PlaceHit.tryParse({'primary': '', 'lat': 1, 'lng': 1}), isNull);
      expect(PlaceHit.tryParse({'primary': 'X', 'lat': 'a', 'lng': 1}), isNull);
    });
  });

  group('MapApi.searchPlaces', () {
    test('queries the backend endpoint and skips malformed rows', () async {
      final api = _Api(() => http.Response(
            jsonEncode({
              'results': [
                {'source': 'community', 'primary': 'Kato Motors', 'lat': 0.3, 'lng': 32.5},
                {'source': 'osm', 'primary': '', 'lat': 0.1, 'lng': 32.1},
              ]
            }),
            200,
            headers: {'content-type': 'application/json'},
          ));
      final hits = await MapApi(api).searchPlaces('kato');
      expect(api.lastPath, '/api/v1/place-search/');
      expect(api.lastQuery, {'q': 'kato'});
      expect(hits.map((h) => h.primary), ['Kato Motors']);
    });

    test('no connection is reported as offline', () async {
      final api = _Api(() => throw Exception('socket'));
      await expectLater(
        MapApi(api).searchPlaces('kato'),
        throwsA(isA<MapApiException>().having((e) => e.isOffline, 'isOffline', true)),
      );
    });
  });
}
