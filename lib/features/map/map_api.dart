import '../../services/record_ids.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../services/api_service.dart';
import 'map_cache.dart';
import 'media_outbox.dart';
import 'map_models.dart';

/// Error from the community map API with a message that is safe to show.
class MapApiException implements Exception {
  MapApiException(this.message, {this.status, this.retryAfterSeconds, this.existingId});

  /// For a duplicate report: the id of the report that is already there.
  final String? existingId;

  final String message;
  final int? status;
  final int? retryAfterSeconds;

  bool get isRateLimited => status == 429;

  /// The request never reached the server (no signal, timeout): safe to queue and retry.
  bool get isOffline => status == null;

  @override
  String toString() => message;
}

/// Community map endpoints (global data, not workspace-scoped).
/// Staff-only calls (pending queue, approve, hide) are refused by the server with 403 for
/// everyone else, whatever the UI shows.
class MapApi {
  MapApi(this._api, {MapCache? cache}) : _cache = cache;

  final ApiService _api;
  final MapCache? _cache;

  /// True while the last read was served from the device because the server was unreachable.
  final ValueNotifier<bool> offline = ValueNotifier(false);

  /// Number of writes saved on the device, waiting to be sent.
  final ValueNotifier<int> pendingWrites = ValueNotifier(0);

  /// Called when a write was saved for later instead of sent; the UI says so.
  void Function(String message)? onQueued;

  bool _flushing = false;

  Future<List<MapCategory>> categories() async {
    final raw = await _cachedList('categories', '/api/v1/place-categories/');
    return raw.map(MapCategory.fromJson).toList();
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
    final center = LatLng(lat, lng);
    try {
      final data = await _call('GET', '/api/v1/places/', query: {
        'lat': lat.toString(),
        'lng': lng.toString(),
        'radius': radiusM.round().toString(),
        'limit': limit.toString(),
        if (categories.isNotEmpty) 'category': categories.join(','),
        if (query.isNotEmpty) 'q': query,
        if (specializations.isNotEmpty) 'specialization': specializations.join(','),
      });
      final raw = _rawResults(data);
      offline.value = false;
      await _safeCache(() => _cache?.savePlaces(
            raw,
            center: center,
            radiusM: radiusM,
            // Only a complete, unfiltered answer can tell us what has disappeared.
            authoritative: categories.isEmpty &&
                query.isEmpty &&
                specializations.isEmpty &&
                raw.length < limit,
          ));
      return raw.map(MapPlace.fromJson).toList();
    } on MapApiException catch (e) {
      final cache = _cache;
      if (!e.isOffline || cache == null) rethrow;
      offline.value = true;
      final raw = await cache.placesNear(
        center: center,
        radiusM: radiusM,
        categories: categories,
        query: query,
        specializations: specializations,
        limit: limit,
      );
      return raw.map(MapPlace.fromJson).toList();
    }
  }

  /// Trip-planning search: community places first, then OpenStreetMap (server-side).
  Future<List<PlaceHit>> searchPlaces(String query) async {
    final data = await _call('GET', '/api/v1/place-search/', query: {'q': query});
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(PlaceHit.tryParse)
        .whereType<PlaceHit>()
        .toList();
  }

  Future<List<Specialization>> specializations() async {
    final raw = await _cachedList('specializations', '/api/v1/place-specializations/');
    return raw.map(Specialization.fromJson).toList();
  }

  /// Writes below return true when sent and false when saved on the device for later.
  Future<bool> reportFuelPrice(String placeId, String fuelType, int priceUgx) => _write(
      'price',
      {'place_id': placeId, 'fuel_type': fuelType, 'price_ugx': priceUgx},
      'Saved on your phone. The price will be sent when you are back online.');

  Future<void> proposeEdit(String placeId, Map<String, dynamic> changes) =>
      _call('POST', '/api/v1/places/$placeId/edits/', body: changes);

  /// Returns null when the place was saved on the device to be sent later.
  Future<MapPlace?> createPlace(Map<String, dynamic> body) async {
    try {
      final data = await _call('POST', '/api/v1/places/', body: body);
      return MapPlace.fromJson(data as Map<String, dynamic>);
    } on MapApiException catch (e) {
      if (!e.isOffline || _cache == null) rethrow;
      await _queue('place', body,
          'Saved on your phone. The place will be sent when you are back online.');
      return null;
    }
  }

  Future<List<MapReview>> reviews(String placeId) async {
    final data = await _call('GET', '/api/v1/places/$placeId/reviews/');
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(MapReview.fromJson)
        .toList();
  }

  Future<bool> saveReview(String placeId, int rating, String text) => _write(
      'review',
      {'place_id': placeId, 'rating': rating, 'text': text},
      'Saved on your phone. Your review will be sent when you are back online.');

  Future<void> deleteReview(String placeId) =>
      _call('DELETE', '/api/v1/places/$placeId/reviews/');

  // ---- road reports ----
  Future<List<RoadReport>> reportsNearby({
    required double lat,
    required double lng,
    required double radiusM,
    Set<String>? kinds,
  }) async {
    final center = LatLng(lat, lng);
    final radius = radiusM.round().clamp(1, 25000);
    try {
      final data = await _call('GET', '/api/v1/road-reports/', query: {
        'lat': lat.toString(),
        'lng': lng.toString(),
        'radius': radius.toString(),
        'limit': '100',
        if (kinds != null) 'kind': kinds.join(','),
      });
      final raw = _rawResults(data);
      await _safeCache(() => _cache?.saveReports(raw,
          center: center,
          radiusM: radius.toDouble(),
          authoritative: raw.length < 100,
          kinds: kinds));
      return raw.map(RoadReport.fromJson).toList();
    } on MapApiException catch (e) {
      final cache = _cache;
      if (!e.isOffline || cache == null) rethrow;
      final raw = await cache.reportsNear(
          center: center, radiusM: radius.toDouble(), kinds: kinds);
      return raw.map(RoadReport.fromJson).toList();
    }
  }

  // ---- pictures (places, reports) -----------------------------------------------------

  Future<List<MediaItem>> pictures(String purpose, String targetId) async {
    final data = await call('GET', '/api/v1/media/',
        query: {'purpose': purpose, 'target_id': targetId});
    return [
      for (final e in (data is List ? data : const []))
        if (e is Map) MediaItem.fromJson(Map<String, dynamic>.from(e))
    ];
  }

  /// Uploads one picture. Throws [MapApiException] with a readable message when refused.
  Future<MediaItem> uploadPicture(
      String purpose, String targetId, List<int> bytes, String filename,
      {bool video = false}) async {
    final res = await _api.postMultipart(
      '/api/v1/media/',
      {'purpose': purpose, 'target_id': targetId, if (video) 'kind': 'video'},
      [(field: 'file', filename: filename, bytes: bytes)],
    );
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode != 201 || body is! Map) {
      throw MapApiException(
          body is Map && body['detail'] != null
              ? '${body['detail']}'
              : 'Could not upload that picture.',
          status: res.statusCode);
    }
    return MediaItem.fromJson(Map<String, dynamic>.from(body));
  }

  Future<void> deletePicture(String id) async {
    final res = await _api.request('DELETE', '/api/v1/media/$id/');
    if (res.statusCode != 204) {
      throw MapApiException('Could not delete that picture.', status: res.statusCode);
    }
  }

  /// The underlying API client (for features that upload on their own, like queued videos).
  ApiService get service => _api;

  Future<bool> createReport({
    required String kind,
    required String note,
    required double lat,
    required double lng,
  }) =>
      _write(
          'report',
          {'kind': kind, 'note': note, 'latitude': lat, 'longitude': lng},
          'Saved on your phone. The report will be posted when you are back online.');

  /// Like [createReport] but also returns the new report's id when it was posted straight
  /// away, so pictures can be attached to it. `sent == false` means it was saved for later.
  Future<({bool sent, String? id})> createReportWithId({
    required String kind,
    required String note,
    required double lat,
    required double lng,
  }) async {
    // The id is chosen here so videos recorded while offline can point at the report.
    final id = newUuid();
    final payload = {'id': id, 'kind': kind, 'note': note, 'latitude': lat, 'longitude': lng};
    try {
      final data = await _call('POST', '/api/v1/road-reports/', body: payload);
      return (sent: true, id: data is Map ? data['id']?.toString() : id);
    } on MapApiException catch (e) {
      if (!e.isOffline || _cache == null) rethrow;
      await _queue('report', payload,
          'Saved on your phone. The report will be posted when you are back online.');
      return (sent: false, id: id);
    }
  }

  Future<bool> voteReport(String id, String value) => _write('vote',
      {'id': id, 'value': value}, 'Saved on your phone. Your vote will be sent when you are back online.');

  Future<void> resolveReport(String id) =>
      _call('POST', '/api/v1/road-reports/$id/resolve/');

  // ---- flags ----
  Future<bool> flag({
    required String targetType,
    required String targetId,
    required String reason,
  }) =>
      _write(
          'flag',
          {'target_type': targetType, 'target_id': targetId, 'reason': reason},
          'Saved on your phone. Your flag will be sent when you are back online.');

  // ---- staff only (server-enforced) ----
  /// Paging info of the most recent moderation list call (edits, flags, activity).
  PageMeta? lastMeta;

  Future<List<ModEdit>> pendingEdits({Map<String, String>? query}) async {
    final data = await _call('GET', '/api/v1/place-edits/', query: query);
    lastMeta = PageMeta.from(data);
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(ModEdit.fromJson)
        .toList();
  }

  Future<void> acceptEdit(String id) =>
      _call('POST', '/api/v1/place-edits/$id/accept/');

  Future<void> rejectEdit(String id) =>
      _call('POST', '/api/v1/place-edits/$id/reject/');

  Future<List<ModFlag>> openFlags({Map<String, String>? query}) async {
    final data = await _call('GET', '/api/v1/community-flags/', query: query);
    lastMeta = PageMeta.from(data);
    return ((data as Map<String, dynamic>)['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(ModFlag.fromJson)
        .toList();
  }

  /// action: 'hide' or 'dismiss'. Closes every open flag on the same item.
  Future<void> resolveFlag(String id, String action) =>
      _call('POST', '/api/v1/community-flags/$id/resolve/', body: {'action': action});

  Future<List<AuditEntry>> auditLog({Map<String, String>? query}) async {
    final data = await _call('GET', '/api/v1/community-audit/', query: query);
    lastMeta = PageMeta.from(data);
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

  // ---- offline plumbing ----

  /// Loads the saved outbox size (call when the map opens).
  Future<void> refreshPending() async {
    final cache = _cache;
    if (cache == null) return;
    pendingWrites.value = await _safeCount(cache);
  }

  Future<int> _safeCount(MapCache cache) async {
    try {
      return await cache.outboxCount();
    } catch (_) {
      return 0;
    }
  }

  Future<void> _safeCache(Future<void>? Function() op) async {
    try {
      await op();
    } catch (e) {
      // The cache is an optimisation: a storage error must never break the online map.
      debugPrint('[map] cache error: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _cachedList(String key, String path) async {
    try {
      final data = await _call('GET', path);
      final raw = (data as List).whereType<Map<String, dynamic>>().toList();
      await _safeCache(() => _cache?.putList(key, raw));
      return raw;
    } on MapApiException catch (e) {
      final saved = e.isOffline ? await _cache?.getList(key) : null;
      if (saved == null) rethrow;
      return saved;
    }
  }

  /// Sends a write, or saves it for later when the server cannot be reached.
  Future<bool> _write(String kind, Map<String, dynamic> payload, String queuedMessage) async {
    try {
      await _send(kind, payload);
      return true;
    } on MapApiException catch (e) {
      if (!e.isOffline || _cache == null) rethrow;
      await _queue(kind, payload, queuedMessage);
      return false;
    }
  }

  Future<void> _queue(String kind, Map<String, dynamic> payload, String message) async {
    await _cache!.enqueue(kind, payload);
    pendingWrites.value = await _cache.outboxCount();
    onQueued?.call(message);
  }

  Future<void> _send(String kind, Map<String, dynamic> p) {
    switch (kind) {
      case 'report':
        return _sendReport(p);
      case 'vote':
        return _call('POST', '/api/v1/road-reports/${p['id']}/vote/',
            body: {'value': p['value']});
      case 'flag':
        return _call('POST', '/api/v1/community-flags/', body: p);
      case 'price':
        return _call('POST', '/api/v1/places/${p['place_id']}/fuel-prices/',
            body: {'fuel_type': p['fuel_type'], 'price_ugx': p['price_ugx']});
      case 'review':
        return _call('POST', '/api/v1/places/${p['place_id']}/reviews/',
            body: {'rating': p['rating'], 'text': p['text']});
      case 'place':
        return _call('POST', '/api/v1/places/', body: p);
    }
    throw MapApiException('Unknown queued action: $kind', status: 400);
  }

  /// Posts a report saved offline. Pictures and videos saved for it point at the id the phone
  /// chose; if the server ends up with a different id (or an identical report is already
  /// there), they are moved to that one so they still upload.
  Future<void> _sendReport(Map<String, dynamic> p) async {
    final mine = '${p['id']}';
    try {
      final data = await _call('POST', '/api/v1/road-reports/', body: p);
      final actual = data is Map ? data['id']?.toString() : null;
      if (actual != null && actual != mine) {
        await MediaOutbox.instance.retarget('report', mine, actual);
      }
    } on MapApiException catch (e) {
      if (e.existingId != null && e.existingId != mine) {
        await MediaOutbox.instance.retarget('report', mine, e.existingId!);
      }
      rethrow;
    }
  }

  /// Sends saved writes in order. Stops at the first one that cannot go through right now
  /// (offline, rate limited, signed out, server error) and keeps it. A write the server
  /// rejects for good (validation, duplicate, not allowed) is dropped, since retrying cannot
  /// help. Returns how many were delivered.
  Future<int> flushOutbox() async {
    final cache = _cache;
    if (cache == null || _flushing) return 0;
    _flushing = true;
    var sent = 0;
    try {
      for (final item in await cache.outbox()) {
        try {
          await _send(item.kind, item.payload);
          await cache.remove(item.id);
          sent++;
        } on MapApiException catch (e) {
          if (e.isOffline) break; // still no connection: keep everything, count no attempt
          if (e.isRateLimited || e.status == 401 || (e.status ?? 0) >= 500) {
            await cache.markFailed(item.id, e.message);
            break;
          }
          await cache.remove(item.id); // permanently refused
        }
      }
    } finally {
      _flushing = false;
      pendingWrites.value = await _safeCount(cache);
    }
    return sent;
  }

  // ---- plumbing ----
  List<Map<String, dynamic>> _rawResults(Object? data) =>
      ((data as Map<String, dynamic>)['results'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();

  List<MapPlace> _results(Object? data) =>
      _rawResults(data).map(MapPlace.fromJson).toList();

  /// For other feature APIs (trackers): the same request handling and error mapping.
  Future<Object?> call(String method, String path,
          {Map<String, String>? query, Object? body}) =>
      _call(method, path, query: query, body: body);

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
      existingId: decoded is Map ? decoded['existing_id']?.toString() : null,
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


/// {count, page, pages} that every moderation list answers with.
class PageMeta {
  const PageMeta(this.count, this.page, this.pages);
  final int count;
  final int page;
  final int pages;

  static PageMeta? from(Object? data) {
    if (data is! Map) return null;
    int n(Object? v, int d) => v is int ? v : int.tryParse('$v') ?? d;
    return PageMeta(n(data['count'], 0), n(data['page'], 1), n(data['pages'], 1));
  }
}
