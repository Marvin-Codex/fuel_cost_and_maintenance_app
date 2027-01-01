import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService({String? baseUrl, bool allowInsecure = true})
      : _baseUrl = _validateBaseUrl(baseUrl ?? _defaultBaseUrl, allowInsecure);
  static const String _defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.200.0.144:8000', // Changed to HTTPS default
  );

  static String _validateBaseUrl(String url, bool allowInsecure) {
    final sanitized = url.replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse(sanitized);
    if (!allowInsecure && uri.scheme != 'https') {
      throw ArgumentError(
        'Insecure HTTP URLs are not allowed. Use HTTPS or set allowInsecure=true for local development.',
      );
    }
    return sanitized;
  }

  final String _baseUrl;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _activeWorkspaceId;
  Future<bool>? _refreshing;

  void setActiveWorkspace(String? id) {
    _activeWorkspaceId = (id == null || id.isEmpty) ? null : id;
  }

  String get baseUrl => _baseUrl;

  Future<String?> getToken() => _storage.read(key: 'access_token');

  Future<String?> _getRefreshToken() => _storage.read(key: 'refresh_token');

  Future<void> setToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _storage.delete(key: 'access_token');
      await _storage.delete(key: 'refresh_token');
      await _storage.delete(key: 'access_snapshot');
      await _storage.delete(key: 'user_profile');
      avatarUrl.value = null;
    } else {
      await _storage.write(key: 'access_token', value: token);
    }
  }

  /// The signed-in user's picture URL (null when none); the app bar listens to this.
  static final ValueNotifier<String?> avatarUrl = ValueNotifier<String?>(null);

  Future<void> cacheUserProfile(Map<String, dynamic> profile) {
    avatarUrl.value = profile['avatar_url'] as String?;
    return _storage.write(key: 'user_profile', value: jsonEncode(profile));
  }

  /// Sets or replaces the profile picture. Returns the new URL, or throws with a message.
  Future<String> uploadAvatar(List<int> bytes, String filename) async {
    final res = await postMultipart('/api/v1/media/avatar/', const {},
        [(field: 'file', filename: filename, bytes: bytes)]);
    final data = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode != 201 || data is! Map || data['avatar_url'] == null) {
      throw Exception(data is Map && data['detail'] != null
          ? '${data['detail']}'
          : 'Could not upload that picture.');
    }
    final url = '${data['avatar_url']}';
    await _setAvatar(url);
    return url;
  }

  Future<void> removeAvatar() async {
    final res = await request('DELETE', '/api/v1/media/avatar/');
    if (res.statusCode != 204) {
      throw Exception('Could not remove your picture.');
    }
    await _setAvatar(null);
  }

  Future<void> _setAvatar(String? url) async {
    final cached = await getCachedUserProfile() ?? <String, dynamic>{};
    await cacheUserProfile({...cached, 'avatar_url': url});
  }

  Future<Map<String, dynamic>?> getCachedUserProfile() async {
    final value = await _storage.read(key: 'user_profile');
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) {
        avatarUrl.value = decoded['avatar_url'] as String?;
        return decoded;
      }
      return null;
    } on FormatException {
      await _storage.delete(key: 'user_profile');
      return null;
    }
  }

  Future<void> cacheAccessSnapshot(Map<String, dynamic> snapshot) =>
      _storage.write(key: 'access_snapshot', value: jsonEncode(snapshot));

  Future<Map<String, dynamic>?> getCachedAccessSnapshot() async {
    final value = await _storage.read(key: 'access_snapshot');
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      await _storage.delete(key: 'access_snapshot');
      return null;
    }
  }

  Future<Map<String, dynamic>?> getCachedPreferences() async {
    final value = await _storage.read(key: 'user_preferences');
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      await _storage.delete(key: 'user_preferences');
      return null;
    }
  }

  Future<void> cachePreferences(Map<String, dynamic> preferences) =>
      _storage.write(key: 'user_preferences', value: jsonEncode(preferences));

  Future<Map<String, String>> _headers({bool json = true}) async {
    final headers = <String, String>{};
    if (json) headers['Content-Type'] = 'application/json';
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (_activeWorkspaceId != null) {
      headers['X-Workspace'] = _activeWorkspaceId!;
    }
    return headers;
  }

  Future<http.Response> _send(
    Future<http.Response> Function(Map<String, String>) request, {
    bool json = true,
  }) async {
    var response = await request(await _headers(json: json));
    if (response.statusCode == 401 && await _refreshAccessToken()) {
      response = await request(await _headers(json: json));
    }
    lastFailure = response.statusCode >= 400 ? _describeFailure(response) : null;
    final why = _suspension(response);
    if (why != null) suspended.value = why;
    if (_needsPasswordChange(response)) passwordChangeRequired.value = true;
    return response;
  }

  /// Set when the server says this account is suspended (any call); the app signs out and shows it.
  final ValueNotifier<String?> suspended = ValueNotifier<String?>(null);

  /// True when an admin issued a temporary password that has not been replaced yet.
  final ValueNotifier<bool> passwordChangeRequired = ValueNotifier<bool>(false);

  static bool _needsPasswordChange(http.Response r) {
    if (r.statusCode != 403) return false;
    try {
      final d = jsonDecode(r.body);
      return d is Map && d['code'] == 'password_change_required';
    } catch (_) {
      return false;
    }
  }

  static String? _suspension(http.Response r) {
    if (r.statusCode != 403) return null;
    try {
      final d = jsonDecode(r.body);
      if (d is Map && d['code'] == 'account_suspended') {
        return (d['detail'] ?? 'Your account is suspended.').toString();
      }
    } catch (_) {}
    return null;
  }

  /// Why the most recent call was refused ("400: name: This field is required."), or null when it
  /// worked. Sync reads this right after a failed upload so problems are not silent.
  String? lastFailure;

  static String _describeFailure(http.Response r) {
    var detail = '';
    try {
      final d = jsonDecode(r.body);
      if (d is Map) {
        if (d['detail'] != null) {
          detail = d['detail'].toString();
        } else if (d.isNotEmpty) {
          final e = d.entries.first;
          final v = e.value is List && (e.value as List).isNotEmpty ? (e.value as List).first : e.value;
          detail = '${e.key}: $v';
        }
      }
    } catch (_) {}
    if (detail.length > 140) detail = '${detail.substring(0, 140)}…';
    return detail.isEmpty ? 'HTTP ${r.statusCode}' : 'HTTP ${r.statusCode} - $detail';
  }

  /// Generic authenticated call for features that have their own client (e.g. the
  /// community map). Same headers and 401 -> refresh -> retry as every other call.
  Future<http.Response> request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) {
    final uri = _uri(path, query);
    final encoded = body == null ? null : jsonEncode(body);
    return _send(
      (headers) {
        switch (method) {
          case 'POST':
            return http.post(uri, headers: headers, body: encoded);
          case 'PATCH':
            return http.patch(uri, headers: headers, body: encoded);
          case 'DELETE':
            return http.delete(uri, headers: headers);
          default:
            return http.get(uri, headers: headers);
        }
      },
      json: encoded != null,
    );
  }

  /// Multipart POST (payment screenshots). Same auth, workspace header and 401 retry.
  Future<http.Response> postMultipart(
    String path,
    Map<String, String> fields,
    List<({String field, String filename, List<int> bytes})> files,
  ) {
    final uri = _uri(path, null);
    return _send(
      (headers) async {
        final req = http.MultipartRequest('POST', uri)
          ..headers.addAll(headers)
          ..fields.addAll(fields);
        for (final f in files) {
          req.files.add(http.MultipartFile.fromBytes(f.field, f.bytes,
              filename: f.filename));
        }
        return http.Response.fromStream(await req.send());
      },
      json: false,
    );
  }

  Future<bool> _refreshAccessToken() {
    return _refreshing ??= _performTokenRefresh().whenComplete(() {
      _refreshing = null;
    });
  }

  Future<bool> _performTokenRefresh() async {
    final refresh = await _getRefreshToken();
    if (refresh == null || refresh.isEmpty) return false;
    final response = await http.post(
      _uri('/api/v1/auth/refresh/'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh': refresh}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await setToken(null);
      return false;
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final access = data['access'] as String?;
    if (access == null || access.isEmpty) return false;
    await setToken(access);
    final rotatedRefresh = data['refresh'] as String?;
    if (rotatedRefresh != null && rotatedRefresh.isNotEmpty) {
      await _storage.write(key: 'refresh_token', value: rotatedRefresh);
    }
    return true;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final p = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_baseUrl$p').replace(queryParameters: query);
  }

  /// Replaces the stored token pair (after a password change hands this device fresh ones).
  Future<void> storeTokens(String access, String? refresh) async {
    await _storage.write(key: 'access_token', value: access);
    if (refresh != null) {
      await _storage.write(key: 'refresh_token', value: refresh);
    }
  }

  Future<Map<String, dynamic>?> login(String username, String password) async {
    final res = await http.post(
      _uri('/api/v1/auth/login/'),
      headers: await _headers(),
      body: jsonEncode({'username': username, 'password': password}),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      // A new sign-in starts clean: never inherit the previous account's cached
      // rights (staff / superuser) or profile.
      await _storage.delete(key: 'access_snapshot');
      await _storage.delete(key: 'user_profile');
      final access = data['access'] as String?;
      if (access != null) await setToken(access);
      final refresh = data['refresh'] as String?;
      if (refresh != null) {
        await _storage.write(key: 'refresh_token', value: refresh);
      }
      return data;
    }
    final why = _suspension(res);
    if (why != null) throw Exception(why);
    return null;
  }

  /// Ways to reach sales ({email, phone, whatsapp}); empty when the server can't be reached.
  Future<Map<String, String>> salesChannels() async {
    try {
      final res = await http.get(_uri('/api/v1/billing/contact/'), headers: await _headers(json: false));
      if (res.statusCode == 200) {
        final d = jsonDecode(res.body) as Map<String, dynamic>;
        return {for (final k in ['email', 'phone', 'whatsapp']) k: '${d[k] ?? ''}'};
      }
    } catch (_) {}
    return {'email': '', 'phone': '', 'whatsapp': ''};
  }

  /// Sends a sales enquiry. Returns null on success, otherwise a message to show the person.
  Future<String?> sendSalesInquiry(Map<String, dynamic> fields) async {
    try {
      final res = await http.post(_uri('/api/v1/billing/contact/'),
          headers: await _headers(), body: jsonEncode({...fields, 'source': 'app'}));
      if (res.statusCode >= 200 && res.statusCode < 300) return null;
      if (res.statusCode == 429) return 'Too many messages from this device. Please try again later.';
      final d = jsonDecode(res.body);
      if (d is Map) {
        for (final v in d.values) {
          final s = v is List && v.isNotEmpty ? '${v.first}' : (v is String ? v : '');
          if (s.isNotEmpty) return s;
        }
      }
    } catch (_) {
      return 'Could not reach the server. Check your connection and try again.';
    }
    return 'We could not send your message. Please try again.';
  }

  Future<bool> register(String username, String email, String password) async {
    final res = await http.post(
      _uri('/api/v1/auth/register/'),
      headers: await _headers(),
      body: jsonEncode({
        'username': username,
        'email': email,
        'password': password,
        // The sign-up screen only gets here after the person ticked the box.
        'accept_terms': true,
      }),
    );
    return res.statusCode >= 200 && res.statusCode < 300;
  }

  Future<Map<String, dynamic>?> getAccess() async {
    final res = await _send(
      (headers) => http.get(_uri('/api/v1/auth/me/access/'), headers: headers),
      json: false,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body);
      if (data is List && data.isNotEmpty) {
        return data.first as Map<String, dynamic>;
      }
      if (data is Map<String, dynamic>) {
        if (data['results'] is List && (data['results'] as List).isNotEmpty) {
          return (data['results'] as List).first as Map<String, dynamic>;
        }
        return data;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchUserProfile() async {
    final response = await _send(
      (headers) => http.get(_uri('/api/v1/auth/me/'), headers: headers),
      json: false,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    final data = jsonDecode(response.body);
    return data is Map<String, dynamic> ? data : null;
  }

  Future<List<Map<String, dynamic>>> listVehicles({
    bool includeInactive = false,
  }) async {
    return _list('/api/v1/vehicles/',
        includeInactive ? {'include_inactive': 'true'} : null);
  }

  Future<bool> deactivateVehicle(String id) =>
      _vehicleLifecycleAction(id, 'deactivate');

  Future<bool> reactivateVehicle(String id) =>
      _vehicleLifecycleAction(id, 'reactivate');

  Future<bool> _vehicleLifecycleAction(String id, String action) async {
    final response = await _send(
      (headers) =>
          http.post(_uri('/api/v1/vehicles/$id/$action/'), headers: headers),
    );
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  /// Sends a real dashboard reading. True when the server dealt with it (accepted, or refused
  /// for good, e.g. below the confirmed reading) so the queue never gets stuck; throws if offline.
  Future<bool> confirmOdometer(String vehicleId, int reading) async {
    final response = await _send(
      (headers) => http.post(
        _uri('/api/v1/vehicles/$vehicleId/odometer/'),
        headers: headers,
        body: jsonEncode({'reading': reading}),
      ),
    );
    final code = response.statusCode;
    return (code >= 200 && code < 300) || code == 400 || code == 404;
  }

  Future<bool> permanentlyDeleteVehicle(String id, String confirmation) async {
    final response = await _send(
      (headers) => http.post(
        _uri('/api/v1/vehicles/$id/hard_delete/'),
        headers: headers,
        body: jsonEncode({'confirm': confirmation}),
      ),
    );
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<List<Map<String, dynamic>>> listVehiclePresets({
    String? category,
    String? search,
    String? bodyType,
    String? make,
    int page = 1,
  }) {
    final query = <String, String>{'page': '$page'};
    if (bodyType != null && bodyType.isNotEmpty) query['body_type'] = bodyType;
    if (make != null && make.isNotEmpty) query['make'] = make;
    if (category != null && category.isNotEmpty) query['category'] = category;
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    return _list('/api/v1/access/vehicle-presets/', query);
  }

  /// Makes available for the chosen preset category (for the make filter).
  Future<List<String>> listPresetMakes({String? category}) async {
    final data = await _getObject('/api/v1/access/vehicle-presets/facets/', {
      if (category != null && category.isNotEmpty) 'category': category,
    });
    final makes = data?['makes'];
    return makes is List ? makes.map((m) => '$m').toList() : <String>[];
  }

  Future<Map<String, dynamic>?> fetchDashboardSummary(String vehicleId) async {
    return _getObject('/api/v1/dashboard/summary/', {'vehicle': vehicleId});
  }

  Future<Map<String, dynamic>?> fetchPreferences() =>
      _getObject('/api/v1/system/preferences/');

  Future<Map<String, dynamic>?> updatePreferences(
      Map<String, dynamic> patch) async {
    final encoded = jsonEncode(patch);
    final response = await _send(
      (headers) => http.patch(
        _uri('/api/v1/system/preferences/'),
        headers: headers,
        body: encoded,
      ),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) return data;
    }
    return null;
  }

  Future<Map<String, dynamic>?> createVehicle(Map<String, dynamic> body) async {
    return _create('/api/v1/vehicles/', body);
  }

  Future<Map<String, dynamic>?> updateVehicle(
      String id, Map<String, dynamic> body) async {
    final response = await _send(
      (headers) => http.patch(
        _uri('/api/v1/vehicles/$id/'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) return data;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> listFuel({String? vehicle}) async {
    final q = vehicle == null ? null : {'vehicle': vehicle};
    return _list('/api/v1/fuel/', q);
  }

  /// Records a new price per litre for a fuel type (the server keeps the history).
  Future<void> setFuelPrice(String fuelType, double price) async {
    try {
      await _create('/api/v1/fuel-prices/',
          {'fuel_type': fuelType, 'price_per_litre': price});
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> createFuel(Map<String, dynamic> body) async {
    return _create('/api/v1/fuel/', body);
  }

  /// All fuel records, or null if they could not be loaded.
  Future<List<Map<String, dynamic>>?> listFuelAll() =>
      _listAll('/api/v1/fuel/');

  /// HTTP status of the edit (so the sync queue can tell "rejected" from "offline").
  Future<int> updateFuelStatus(String id, Map<String, dynamic> body) =>
      _patchStatus('/api/v1/fuel/$id/', body);

  /// Tells the server this phone can receive push notifications for the signed-in account.
  Future<int> registerDevice(String token, String platform) async {
    final encoded = jsonEncode({'token': token, 'platform': platform});
    final res = await _send(
      (headers) => http.post(_uri('/api/v1/notifications/devices/'),
          headers: headers, body: encoded),
    );
    return res.statusCode;
  }

  Future<int> unregisterDevice(String token) async {
    final encoded = jsonEncode({'token': token});
    final res = await _send(
      (headers) => http.delete(_uri('/api/v1/notifications/devices/'),
          headers: headers, body: encoded),
    );
    return res.statusCode;
  }

  Future<int> deleteFuelStatus(String id) => _deleteStatus('/api/v1/fuel/$id/');

  Future<List<Map<String, dynamic>>?> listMaintenanceAll() =>
      _listAll('/api/v1/maintenance-records/');

  Future<int> updateMaintenanceStatus(String id, Map<String, dynamic> body) =>
      _patchStatus('/api/v1/maintenance-records/$id/', body);

  Future<int> deleteMaintenanceStatus(String id) =>
      _deleteStatus('/api/v1/maintenance-records/$id/');

  Future<List<Map<String, dynamic>>> listTrips({String? vehicle}) async {
    return _list(
        '/api/v1/trips/', vehicle == null ? null : {'vehicle': vehicle});
  }

  Future<Map<String, dynamic>?> createTrip(Map<String, dynamic> body) async {
    return _create('/api/v1/trips/', body);
  }

  /// Batch upload GPS points for a completed trip.
  ///
  /// [tripId] is the server-side trip UUID (if available) or local client ID.
  /// [points] list of GpsPoint objects (converted via toJson()).
  ///
  /// Returns a map with 'created_count' and optional 'errors' on success.
  Future<Map<String, dynamic>?> uploadGpsPoints({
    required String tripId,
    required List<Map<String, dynamic>> points,
  }) async {
    final res = await _send(
      (headers) => http.post(
        _uri('/api/v1/trips/$tripId/gps-points/batch/'),
        headers: headers,
        body: jsonEncode({'points': points}),
      ),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body);
      if (data is Map<String, dynamic>) return data;
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchLatestTelemetry(String vehicleId) async {
    return _getObject('/api/v1/telemetry/latest/', {'vehicle': vehicleId});
  }

  Future<List<Map<String, dynamic>>> fetchTelemetryHistory({
    required String vehicleId,
    required Duration period,
  }) async {
    final until = DateTime.now().toUtc();
    final since = until.subtract(period);
    final result = await _getObject('/api/v1/telemetry/history/', {
      'vehicle': vehicleId,
      'since': since.toIso8601String(),
      'until': until.toIso8601String(),
      'limit': '500',
    });
    final rows = result?['results'];
    return rows is List ? rows.cast<Map<String, dynamic>>() : const [];
  }

  Future<List<Map<String, dynamic>>> listTelemetryDevices(
      String vehicleId) async {
    return _list('/api/v1/telemetry/devices/', {'vehicle': vehicleId});
  }

  Future<Map<String, dynamic>?> registerTelemetryDevice({
    required String vehicleId,
    required String name,
  }) async {
    return _create('/api/v1/telemetry/devices/', {
      'vehicle': vehicleId,
      'name': name,
    });
  }

  Future<bool> revokeTelemetryDevice(String deviceId) async {
    final response = await _send(
      (headers) => http.post(
        _uri('/api/v1/telemetry/devices/$deviceId/revoke/'),
        headers: headers,
      ),
    );
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<List<Map<String, dynamic>>> listMaintenance({String? vehicle}) async {
    return _list('/api/v1/maintenance-records/',
        vehicle == null ? null : {'vehicle': vehicle});
  }

  Future<List<Map<String, dynamic>>> listMaintenanceReminders(
      {String? vehicle}) async {
    return _list(
      '/api/v1/maintenance-reminders/',
      vehicle == null ? null : {'vehicle': vehicle},
    );
  }

  Future<bool> completeMaintenanceReminder(String reminderId) async {
    final res = await _send(
      (headers) => http.post(
        _uri('/api/v1/maintenance-reminders/$reminderId/complete/'),
        headers: headers,
      ),
    );
    return res.statusCode >= 200 && res.statusCode < 300;
  }

  Future<Map<String, dynamic>?> createMaintenanceReminder(
          Map<String, dynamic> body) =>
      _create('/api/v1/maintenance-reminders/', body);

  Future<bool> deleteMaintenanceReminder(String reminderId) async {
    final res = await _send(
      (headers) => http.delete(
        _uri('/api/v1/maintenance-reminders/$reminderId/'),
        headers: headers,
      ),
    );
    return (res.statusCode >= 200 && res.statusCode < 300) ||
        res.statusCode == 404;
  }

  Future<bool> dismissMaintenanceReminder(String reminderId) async {
    final res = await _send(
      (headers) => http.post(
        _uri('/api/v1/maintenance-reminders/$reminderId/dismiss/'),
        headers: headers,
      ),
    );
    return res.statusCode >= 200 && res.statusCode < 300;
  }

  Future<Map<String, dynamic>?> createMaintenance(
      Map<String, dynamic> body) async {
    return _create('/api/v1/maintenance-records/', body);
  }

  /// Server analytics report (driving-behaviour figures live on the server). Null when
  /// offline, signed out or not allowed: the page then shows the local figures only.
  Future<Map<String, dynamic>?> fetchAnalyticsReport(
      Map<String, String> query) async {
    try {
      final res = await _send(
        (headers) => http.get(_uri('/api/v1/dashboard/analytics/', query),
            headers: headers),
        json: false,
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> planRoute(String coordinates,
      {bool alternatives = true}) async {
    final res = await _send(
      (headers) => http.get(
        _uri('/api/v1/route/', {
          'coordinates': coordinates,
          'alternatives': alternatives ? 'true' : 'false',
        }),
        headers: headers,
      ),
      json: false,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _list(String path,
          [Map<String, String>? query]) async =>
      await _listAll(path, query) ?? const [];

  /// Every page of a list endpoint, or null if any request failed (so callers can tell "empty"
  /// from "could not load"). The server pages at 20 rows.
  Future<List<Map<String, dynamic>>?> _listAll(String path,
      [Map<String, String>? query]) async {
    final out = <Map<String, dynamic>>[];
    Uri? uri = _uri(path, query);
    for (var page = 0; uri != null && page < 200; page++) {
      final current = uri;
      final res = await _send(
        (headers) => http.get(current, headers: headers),
        json: false,
      );
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final data = jsonDecode(res.body);
      if (data is List) {
        return [...out, ...data.cast<Map<String, dynamic>>()];
      }
      if (data is Map<String, dynamic> && data['results'] is List) {
        out.addAll((data['results'] as List).cast<Map<String, dynamic>>());
        // Rebuild the next URL from our own base (a proxy may report http:// in `next`).
        final next = data['next'];
        final nextPage = next is String && next.isNotEmpty
            ? Uri.tryParse(next)?.queryParameters['page']
            : null;
        uri =
            nextPage == null ? null : _uri(path, {...?query, 'page': nextPage});
      } else {
        return null;
      }
    }
    return out;
  }

  Future<int> _patchStatus(String path, Map<String, dynamic> body) async {
    final encoded = jsonEncode(body);
    final res = await _send(
      (headers) => http.patch(_uri(path), headers: headers, body: encoded),
    );
    return res.statusCode;
  }

  /// Status code of a DELETE (2xx and 404 both mean "gone").
  Future<int> _deleteStatus(String path) async {
    final res =
        await _send((headers) => http.delete(_uri(path), headers: headers));
    return res.statusCode;
  }

  Future<Map<String, dynamic>?> _getObject(String path,
      [Map<String, String>? query]) async {
    final res = await _send(
      (headers) => http.get(_uri(path, query), headers: headers),
      json: false,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body);
      if (data is Map<String, dynamic>) return data;
    }
    return null;
  }

  Future<Map<String, dynamic>?> _create(
      String path, Map<String, dynamic> body) async {
    final encoded = jsonEncode(body);
    final res = await _send(
      (headers) => http.post(
        _uri(path),
        headers: headers,
        body: encoded,
      ),
    );
    lastDeniedCode = null;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    if (res.statusCode == 403) {
      try {
        final d = jsonDecode(res.body);
        if (d is Map) lastDeniedCode = d['code']?.toString();
      } catch (_) {}
    }
    return null;
  }

  /// The `code` of the last 403 from a create call (`limit_exceeded`, `plan_required`, ...),
  /// so sync can tell "blocked by the package" from "try again later".
  String? lastDeniedCode;
}
