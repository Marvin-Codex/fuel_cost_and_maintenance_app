import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'local_vehicle_store.dart' show ensureUnknownVehicleRow;
import '../models/gps_point.dart';

/// Drift-backed persistent store for trip GPS points.
///
/// Follows the same pattern as `LocalTripStore`: caller injects the shared
/// [AppDatabase]; stores do not own connections.
class LocalGpsStore {
  LocalGpsStore(this._db);

  final AppDatabase _db;

  /// Loads all recorded GPS points for [tripId] ordered by timestamp.
  Future<List<GpsPoint>> getPointsForTrip(String tripId) async {
    final query = _db.select(_db.gpsPoints)
      ..where((row) => row.tripId.equals(tripId))
      ..orderBy([(row) => OrderingTerm.asc(row.timestamp)]);
    final rows = await query.get();
    return rows.map(_fromRow).toList();
  }

  /// Points for [tripId] that haven't been batch-uploaded yet.
  Future<List<GpsPoint>> getUnsyncedPointsForTrip(String tripId) async {
    final query = _db.select(_db.gpsPoints)
      ..where((row) => row.tripId.equals(tripId) & row.syncedAt.isNull())
      ..orderBy([(row) => OrderingTerm.asc(row.timestamp)]);
    final rows = await query.get();
    return rows.map(_fromRow).toList();
  }

  /// Appends a single GPS point.
  Future<void> addPoint({
    required String tripId,
    required String vehicleId,
    required GpsPoint point,
  }) async {
    await _db.into(_db.gpsPoints).insert(_toCompanion(tripId, vehicleId, point));
  }

  /// Appends multiple points in a single transaction.
  Future<int> addPointsBatch({
    required String tripId,
    required String vehicleId,
    required List<GpsPoint> points,
  }) async {
    if (points.isEmpty) return 0;
    if (vehicleId == 'unknown') await ensureUnknownVehicleRow(_db);
    await _db.transaction(() async {
      await _db.batch((batch) {
        for (final point in points) {
          batch.insert(_db.gpsPoints, _toCompanion(tripId, vehicleId, point));
        }
      });
      // Add to sync queue for GPS points (if local trip)
      if (!tripId.startsWith('server-')) {
        final payload = jsonEncode({
          'trip_id': tripId,
          'vehicle_id': vehicleId,
          'points': points.map((p) => {
            'id': p.id,
            'latitude': p.latitude,
            'longitude': p.longitude,
            'altitude': p.altitude,
            'speed_kmh': p.speedKmh,
            'heading': p.heading,
            'odometer': p.odometer,
            'speed_accuracy_kmh': p.speedAccuracyKmh,
            'horizontal_accuracy': p.horizontalAccuracy,
            'timestamp': p.timestamp.toIso8601String(),
          }).toList(),
        });
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('gps_points'),
                recordId: Value(tripId),
                operation: const Value('create'),
                payload: Value(payload),
                createdAt: Value(DateTime.now()),
              ),
            );
      }
    });
    return points.length;
  }

  /// Marks a collection of points as uploaded.
  Future<void> markSynced(Iterable<String> pointIds) async {
    final ids = pointIds.where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty) return;
    final now = DateTime.now();
    await (_db.update(_db.gpsPoints)..where((row) => row.id.isIn(ids))).write(
      GpsPointsCompanion(syncedAt: Value(now)),
    );
  }

  /// Drops every point attached to [tripId].
  Future<void> deletePointsForTrip(String tripId) async {
    await (_db.delete(_db.gpsPoints)
          ..where((row) => row.tripId.equals(tripId)))
        .go();
  }

  /// Total count of recorded GPS points across all trips (useful for metrics).
  Future<int> countAll() async {
    final count = _db.gpsPoints.id.count();
    final row = await (_db.selectOnly(_db.gpsPoints)..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  GpsPoint _fromRow(GpsPointRecord row) => GpsPoint(
        id: row.id,
        latitude: row.latitude,
        longitude: row.longitude,
        altitude: row.altitude,
        speedKmh: row.speedKmh,
        heading: row.heading,
        odometer: row.odometer,
        speedAccuracyKmh: row.speedAccuracyKmh,
        horizontalAccuracy: row.horizontalAccuracy,
        timestamp: row.timestamp,
      );

  GpsPointsCompanion _toCompanion(
    String tripId,
    String vehicleId,
    GpsPoint point,
  ) {
    final id = point.id.isNotEmpty
        ? point.id
        : 'gps-${DateTime.now().microsecondsSinceEpoch}-${point.timestamp.millisecondsSinceEpoch}';
    return GpsPointsCompanion(
      id: Value(id),
      tripId: Value(tripId),
      vehicleId: Value(vehicleId),
      latitude: Value(point.latitude),
      longitude: Value(point.longitude),
      altitude: Value(point.altitude),
      speedKmh: Value(point.speedKmh),
      heading: Value(point.heading),
      odometer: Value(point.odometer),
      speedAccuracyKmh: Value(point.speedAccuracyKmh),
      horizontalAccuracy: Value(point.horizontalAccuracy),
      timestamp: Value(point.timestamp),
      createdAt: Value(DateTime.now()),
    );
  }
}
