import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../services/api_service.dart';
import 'map_models.dart';

/// Error from the community map API with a message that is safe to show.
class MapApiException implements Exception {
  MapApiException(this.message, {this.status, this.retryAfterSeconds});

  final String message;
  final int? status;
  final int? retryAfterSeconds;

  bool get isRateLimited => status == 429;

  @override
  String toString() => message;
}

/// Community map endpoints (global data, not workspace-scoped).
/// Staff-only calls (pending queue, approve, hide) are refused by the server with 403 for
/// everyone else, whatever the UI shows.
class MapApi {
  MapApi(this._api);

  final ApiService _api;

  Future<List<MapCategory>> categories() async {
    final data = await _call('GET', '/api/v1/place-categories/');
    return (data as List)
        .whereType<Map<String, dynamic>>()
        .map(MapCategory.fromJson)
        .toList();
  }

  Future<List<MapPlace>> nearby({
    required double lat,
    required double lng,
    required double radiusM,
    List<String> categories = const [],
    String query = '',
    List<String> specializations = const [],
    int limit = 100,
  }) async {
    final data = await _call('GET', '/api/v1/places/', query: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radiusM.round().toString(),
      'limit': limit.toString(),
      if (categories.isNotEmpty) 'category': categories.join(','),
      if (query.isNotEmpty) 'q': query,
      if (specializations.isNotEmpty) 'specialization': specializations.join(','),
    });
    return _results(data);
  }

  Future<List<Specialization>> specializations() async {
    final data = await _call('GET', '/api/v1/place-specializations/');
    return (data as List)
        .whereType<Map<String, dynamic>>()
        .map(Specialization.fromJson)
        .toList();
  }

  Future<void> reportFuelPrice(String placeId, String fuelType, int priceUgx) =>
      _call('POST', '/api/v1/places/$placeId/fuel-prices/',
          body: {'fuel_type': fuelType, 'price_ugx': priceUgx});

  Future<void> proposeEdit(String placeId, Map<String, dynamic> changes) =>
      _call('POST', '/api/v1/places/$placeId/edits/', body: changes);

  Future<MapPlace> createPlace(Map<String, dynamic> body) async {
    final data = await _call('POST', '/api/v1/places/', body: body);
    return MapPlace.fromJson(data as Map<String, dynamic>);
  }

  Future<List<MapReview>> reviews(String placeId) async {
    final data = await _call('GET', '/api/v1/places/$placeId/reviews/');
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(MapReview.fromJson)
        .toList();
  }

  Future<void> saveReview(String placeId, int rating, String text) => _call(
        'POST',
        '/api/v1/places/$placeId/reviews/',
        body: {'rating': rating, 'text': text},
      );

  Future<void> deleteReview(String placeId) =>
      _call('DELETE', '/api/v1/places/$placeId/reviews/');

  // ---- road reports ----
  Future<List<RoadReport>> reportsNearby({
    required double lat,
    required double lng,
    required double radiusM,
  }) async {
    final data = await _call('GET', '/api/v1/road-reports/', query: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radiusM.round().clamp(1, 25000).toString(),
      'limit': '100',
    });
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(RoadReport.fromJson)
        .toList();
  }

  Future<void> createReport({
    required String kind,
    required String note,
    required double lat,
    required double lng,
  }) =>
      _call('POST', '/api/v1/road-reports/', body: {
        'kind': kind,
        'note': note,
        'latitude': lat,
        'longitude': lng,
      });

  Future<void> voteReport(String id, String value) =>
      _call('POST', '/api/v1/road-reports/$id/vote/', body: {'value': value});

  Future<void> resolveReport(String id) =>
      _call('POST', '/api/v1/road-reports/$id/resolve/');

  // ---- flags ----
  Future<void> flag({
    required String targetType,
    required String targetId,
    required String reason,
  }) =>
      _call('POST', '/api/v1/community-flags/', body: {
        'target_type': targetType,
        'target_id': targetId,
        'reason': reason,
      });

  // ---- staff only (server-enforced) ----
  Future<List<ModEdit>> pendingEdits() async {
    final data = await _call('GET', '/api/v1/place-edits/');
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(ModEdit.fromJson)
        .toList();
  }

  Future<void> acceptEdit(String id) =>
      _call('POST', '/api/v1/place-edits/$id/accept/');

  Future<void> rejectEdit(String id) =>
      _call('POST', '/api/v1/place-edits/$id/reject/');

  Future<List<ModFlag>> openFlags() async {
    final data = await _call('GET', '/api/v1/community-flags/');
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(ModFlag.fromJson)
        .toList();
  }

  /// action: 'hide' or 'dismiss'. Closes every open flag on the same item.
  Future<void> resolveFlag(String id, String action) =>
      _call('POST', '/api/v1/community-flags/$id/resolve/', body: {'action': action});

  Future<List<AuditEntry>> auditLog() async {
    final data = await _call('GET', '/api/v1/community-audit/');
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(AuditEntry.fromJson)
        .toList();
  }

  Future<void> hideReport(String id) =>
      _call('POST', '/api/v1/road-reports/$id/hide/');


  Future<List<MapPlace>> pending() async {
    final data = await _call('GET', '/api/v1/places/', query: {'status': 'pending'});
    return _results(data);
  }

  Future<void> approve(String placeId) =>
      _call('POST', '/api/v1/places/$placeId/approve/');

  Future<void> hide(String placeId) =>
      _call('POST', '/api/v1/places/$placeId/hide/');

  // ---- plumbing ----
  List<MapPlace> _results(Object? data) =>
      ((data as Map<String, dynamic>)['results'] as List)
          .whereType<Map<String, dynamic>>()
          .map(MapPlace.fromJson)
          .toList();

  Future<Object?> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final http.Response res;
    try {
      res = await _api.request(method, path, query: query, body: body);
    } catch (_) {
      throw MapApiException('No connection. Check your internet and try again.');
    }
    if (res.statusCode == 204) return null;
    Object? decoded;
    try {
      decoded = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;

    if (res.statusCode == 429) {
      final wait = int.tryParse(res.headers['retry-after'] ?? '') ?? 60;
      throw MapApiException(
        'Too many requests. Please wait a moment.',
        status: 429,
        retryAfterSeconds: wait,
      );
    }
    if (res.statusCode == 401) {
      throw MapApiException('Sign in to do that.', status: 401);
    }
    if (res.statusCode == 403) {
      throw MapApiException(
        _firstMessage(decoded) ?? 'You are not allowed to do this.',
        status: 403,
      );
    }
    throw MapApiException(
      _firstMessage(decoded) ??
          (res.statusCode >= 500
              ? 'The server hit a problem (HTTP ${res.statusCode}) loading $path. Please try again, and tell an admin if it keeps happening.'
              : 'Something went wrong (HTTP ${res.statusCode}). Please try again.'),
      status: res.statusCode,
    );
  }

  static String? _firstMessage(Object? body) {
    if (body is! Map<String, dynamic>) return null;
    final detail = body['detail'];
    if (detail is String) return detail;
    for (final value in body.values) {
      if (value is List && value.isNotEmpty && value.first is String) {
        return value.first as String;
      }
      if (value is String) return value;
    }
    return null;
  }
}
