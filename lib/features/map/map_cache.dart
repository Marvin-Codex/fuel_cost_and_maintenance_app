import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:latlong2/latlong.dart';

/// One queued write waiting for a connection.
class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.kind,
    required this.payload,
    required this.createdAt,
    required this.attempts,
  });

  final int id;
  final String kind;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int attempts;
}

/// Offline storage for the community map, kept in the app's Drift database.
///
/// It uses plain SQL through the database, so no generated code is involved. Server JSON is
/// stored as received and parsed by the normal models, so the offline and online paths build
/// the same objects. Everything here belongs to one signed-in user ([bindOwner]); switching
/// accounts wipes it, so cached rows and queued writes never cross accounts.
class MapCache {
  MapCache(this._db);

  final GeneratedDatabase _db;
  Future<void>? _ready;

  static const _placeTtl = Duration(days: 30);
  static const _maxAttempts = 8;
  static const _distance = Distance();

  Future<void> _ensure() => _ready ??= _create();

  Future<void> _create() async {
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS map_places (id TEXT PRIMARY KEY, lat REAL NOT NULL, lng REAL NOT NULL, json TEXT NOT NULL, saved_at INTEGER NOT NULL)');
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS map_reports (id TEXT PRIMARY KEY, lat REAL NOT NULL, lng REAL NOT NULL, json TEXT NOT NULL, expires_at INTEGER NOT NULL, saved_at INTEGER NOT NULL)');
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS map_kv (key TEXT PRIMARY KEY, json TEXT NOT NULL)');
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS map_outbox (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, payload TEXT NOT NULL, created_at INTEGER NOT NULL, attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT)');
    final cutoff = DateTime.now().subtract(_placeTtl).millisecondsSinceEpoch;
    await _db.customStatement('DELETE FROM map_places WHERE saved_at < ?', [cutoff]);
    await _db.customStatement('DELETE FROM map_reports WHERE expires_at < ?',
        [DateTime.now().millisecondsSinceEpoch]);
  }

  // ---- owner ----

  /// Call once the signed-in user is known. A different owner than last time wipes
  /// everything (cached rows carry per-user fields, and the outbox is that user's).
  Future<void> bindOwner(String owner) async {
    await _ensure();
    final current = await _kvGet('owner');
    if (current == owner) return;
    await clear();
    await _kvPut('owner', owner);
  }

  Future<void> clear() async {
    await _ensure();
    for (final t in ['map_places', 'map_reports', 'map_kv', 'map_outbox']) {
      await _db.customStatement('DELETE FROM $t');
    }
  }

  // ---- key/value (categories, specialties) ----

  Future<String?> _kvGet(String key) async {
    final rows = await _db
        .customSelect('SELECT json FROM map_kv WHERE key = ?',
            variables: [Variable.withString(key)])
        .get();
    return rows.isEmpty ? null : rows.first.read<String>('json');
  }

  Future<void> _kvPut(String key, String value) => _db.customStatement(
      'INSERT OR REPLACE INTO map_kv (key, json) VALUES (?, ?)', [key, value]);

  Future<void> putList(String key, List<Map<String, dynamic>> items) async {
    await _ensure();
    await _kvPut(key, jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>?> getList(String key) async {
    await _ensure();
    final raw = await _kvGet(key);
    if (raw == null) return null;
    return (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().toList();
  }

  // ---- places ----

  double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  /// Stores [places] and, when [authoritative] (an unfiltered, uncapped fetch), drops cached
  /// rows inside the fetched circle that the server no longer returns (hidden or removed).
  Future<void> savePlaces(
    List<Map<String, dynamic>> places, {
    required LatLng center,
    required double radiusM,
    required bool authoritative,
  }) async {
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      for (final p in places) {
        await _db.customStatement(
            'INSERT OR REPLACE INTO map_places (id, lat, lng, json, saved_at) VALUES (?, ?, ?, ?, ?)',
            [p['id'].toString(), _d(p['latitude']), _d(p['longitude']), jsonEncode(p), now]);
      }
      if (authoritative) {
        final keep = places.map((p) => p['id'].toString()).toSet();
        for (final row in await _within('map_places', center, radiusM)) {
          if (!keep.contains(row.$1)) {
            await _db.customStatement('DELETE FROM map_places WHERE id = ?', [row.$1]);
          }
        }
      }
    });
  }

  /// Rows of [table] inside the circle as (id, json).
  Future<List<(String, String)>> _within(
      String table, LatLng center, double radiusM) async {
    final dLat = radiusM / 111320.0;
    final cosLat = math.max(0.01, math.cos(center.latitudeInRad));
    final dLng = radiusM / (111320.0 * cosLat);
    final rows = await _db.customSelect(
      'SELECT id, lat, lng, json FROM $table WHERE lat BETWEEN ? AND ? AND lng BETWEEN ? AND ?',
      variables: [
        Variable.withReal(center.latitude - dLat),
        Variable.withReal(center.latitude + dLat),
        Variable.withReal(center.longitude - dLng),
        Variable.withReal(center.longitude + dLng),
      ],
    ).get();
    final out = <(String, String)>[];
    for (final r in rows) {
      final at = LatLng(r.read<double>('lat'), r.read<double>('lng'));
      if (_distance.as(LengthUnit.Meter, center, at) <= radiusM) {
        out.add((r.read<String>('id'), r.read<String>('json')));
      }
    }
    return out;
  }

  /// Offline equivalent of the places query: nearest first, filtered like the server does.
  Future<List<Map<String, dynamic>>> placesNear({
    required LatLng center,
    required double radiusM,
    List<String> categories = const [],
    String query = '',
    List<String> specializations = const [],
    int limit = 200,
  }) async {
    await _ensure();
    final q = query.trim().toLowerCase();
    final out = <Map<String, dynamic>>[];
    for (final row in await _within('map_places', center, radiusM)) {
      final p = jsonDecode(row.$2) as Map<String, dynamic>;
      // Hidden rows are never cached (the server does not return them); pending rows are
      // only ever returned to their owner or moderators, so listing what was cached is safe.
      if (categories.isNotEmpty && !categories.contains(p['category'])) continue;
      if (q.isNotEmpty) {
        final hay = '${p['name']} ${p['description']} ${p['address_text']} ${p['category_name']}'
            .toLowerCase();
        if (!hay.contains(q)) continue;
      }
      if (specializations.isNotEmpty) {
        final have = ((p['specializations'] as List?) ?? const []).map((e) => '$e').toSet();
        if (!specializations.every(have.contains)) continue;
      }
      p['distance_m'] = _distance
          .as(LengthUnit.Meter, center, LatLng(_d(p['latitude']), _d(p['longitude'])))
          .round();
      out.add(p);
    }
    out.sort((a, b) => (a['distance_m'] as int).compareTo(b['distance_m'] as int));
    return out.take(limit).toList();
  }

  // ---- road reports ----

  Future<void> saveReports(
    List<Map<String, dynamic>> reports, {
    required LatLng center,
    required double radiusM,
    required bool authoritative,
    Set<String>? kinds,
  }) async {
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      for (final r in reports) {
        final exp = DateTime.tryParse('${r['expires_at']}')?.millisecondsSinceEpoch ??
            now + const Duration(hours: 1).inMilliseconds;
        await _db.customStatement(
            'INSERT OR REPLACE INTO map_reports (id, lat, lng, json, expires_at, saved_at) VALUES (?, ?, ?, ?, ?, ?)',
            [r['id'].toString(), _d(r['latitude']), _d(r['longitude']), jsonEncode(r), exp, now]);
      }
      if (authoritative) {
        final keep = reports.map((r) => r['id'].toString()).toSet();
        for (final row in await _within('map_reports', center, radiusM)) {
          if (kinds != null &&
              !kinds.contains((jsonDecode(row.$2) as Map)['kind'])) {
            continue; // a filtered fetch says nothing about other kinds
          }
          if (!keep.contains(row.$1)) {
            await _db.customStatement('DELETE FROM map_reports WHERE id = ?', [row.$1]);
          }
        }
      }
    });
  }

  Future<List<Map<String, dynamic>>> reportsNear(
      {required LatLng center, required double radiusM, Set<String>? kinds}) async {
    await _ensure();
    final now = DateTime.now().millisecondsSinceEpoch;
    final out = <Map<String, dynamic>>[];
    for (final row in await _within('map_reports', center, radiusM)) {
      final r = jsonDecode(row.$2) as Map<String, dynamic>;
      final exp = DateTime.tryParse('${r['expires_at']}')?.millisecondsSinceEpoch;
      if (exp != null && exp < now) continue; // expired reports are never shown
      if (kinds != null && !kinds.contains(r['kind'])) continue;
      r['distance_m'] = _distance
          .as(LengthUnit.Meter, center, LatLng(_d(r['latitude']), _d(r['longitude'])))
          .round();
      out.add(r);
    }
    out.sort((a, b) => (a['distance_m'] as int).compareTo(b['distance_m'] as int));
    return out;
  }

  /// Drops one cached place or report (e.g. after the server says it no longer exists).
  Future<void> forget(String table, String id) async {
    await _ensure();
    await _db.customStatement('DELETE FROM $table WHERE id = ?', [id]);
  }

  // ---- outbox ----

  Future<void> enqueue(String kind, Map<String, dynamic> payload) async {
    await _ensure();
    await _db.customStatement(
        'INSERT INTO map_outbox (kind, payload, created_at) VALUES (?, ?, ?)',
        [kind, jsonEncode(payload), DateTime.now().millisecondsSinceEpoch]);
  }

  Future<List<OutboxItem>> outbox() async {
    await _ensure();
    final rows = await _db.customSelect(
        'SELECT id, kind, payload, created_at, attempts FROM map_outbox ORDER BY id').get();
    return [
      for (final r in rows)
        OutboxItem(
          id: r.read<int>('id'),
          kind: r.read<String>('kind'),
          payload: jsonDecode(r.read<String>('payload')) as Map<String, dynamic>,
          createdAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('created_at')),
          attempts: r.read<int>('attempts'),
        ),
    ];
  }

  Future<int> outboxCount() async {
    await _ensure();
    final rows = await _db.customSelect('SELECT COUNT(*) AS c FROM map_outbox').get();
    return rows.first.read<int>('c');
  }

  Future<void> remove(int id) =>
      _db.customStatement('DELETE FROM map_outbox WHERE id = ?', [id]);

  /// Records a failed attempt; returns false (and drops the item) once it has used up its tries.
  Future<bool> markFailed(int id, String error) async {
    await _db.customStatement(
        'UPDATE map_outbox SET attempts = attempts + 1, last_error = ? WHERE id = ?',
        [error, id]);
    final rows = await _db.customSelect('SELECT attempts FROM map_outbox WHERE id = ?',
        variables: [Variable.withInt(id)]).get();
    if (rows.isNotEmpty && rows.first.read<int>('attempts') >= _maxAttempts) {
      await remove(id);
      return false;
    }
    return true;
  }
}
