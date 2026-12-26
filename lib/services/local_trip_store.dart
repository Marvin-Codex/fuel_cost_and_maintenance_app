import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'local_vehicle_store.dart' show ensureUnknownVehicleRow;
import '../features/trips/odometer_trip.dart';
import '../models/trip.dart' as domain;

/// Drift-backed persistent store for trips. All operations are asynchronous
/// and survive app restarts.
class LocalTripStore {
  LocalTripStore(this._db) : _initialized = Future<void>.value();

  final AppDatabase _db;
  final Future<void> _initialized;
  final List<domain.Trip> _cache = [];

  Future<void> _loadCache() async {
    await _initialized;
    final rows = await _db.select(_db.trips).get();
    _cache
      ..clear()
      ..addAll(rows.map(_tripFromRow));
  }

  /// Loads trips from the database into the synchronous cache. Call once
  /// after construction (e.g. in `State.initState`) before reading `trips`.
  Future<void> load() => _loadCache();

  domain.Trip _tripFromRow(Trip row) => domain.Trip(
        id: row.id,
        vehicleId: row.vehicleId,
        startLocation: row.startLocation,
        destination: row.destination,
        startedAt: row.startedAt,
        endedAt: row.endedAt,
        distanceKm: row.distanceKm,
        startOdometerKm: row.startOdometerKm,
        endOdometerKm: row.endOdometerKm,
        fuelConsumedLiters: row.fuelConsumedLiters,
        fuelPricePerLiter: row.fuelPricePerLiter,
        notes: row.notes,
        clientId: row.clientId,
      );

  TripsCompanion _tripCompanion(domain.Trip trip) => TripsCompanion(
        id: Value(trip.id),
        vehicleId: Value(trip.vehicleId),
        startLocation: Value(trip.startLocation),
        destination: Value(trip.destination),
        startedAt: Value(trip.startedAt),
        endedAt: Value(trip.endedAt),
        distanceKm: Value(trip.distanceKm),
        startOdometerKm: Value(trip.startOdometerKm),
        endOdometerKm: Value(trip.endOdometerKm),
        fuelConsumedLiters: Value(trip.fuelConsumedLiters),
        fuelPricePerLiter: Value(trip.fuelPricePerLiter),
        notes: Value(trip.notes),
        clientId: Value(trip.clientId),
      );

  /// Returns all trips (synchronous cache). Call `load()` first.
  List<domain.Trip> get trips => List.unmodifiable(_cache);

  /// Returns all trips from the database (async, always fresh).
  Future<List<domain.Trip>> get tripsAsync async {
    await _initialized;
    final rows = await _db.select(_db.trips).get();
    return rows.map(_tripFromRow).toList();
  }

  /// Inserts or replaces a trip by id.
  Future<void> upsertTrip(domain.Trip trip) async {
    await _initialized;
    if (trip.vehicleId == domain.unknownVehicleId) await ensureUnknownVehicleRow(_db);
    await _db.transaction(() async {
      await _db.into(_db.trips).insert(
        _tripCompanion(trip),
        mode: InsertMode.replace,
      );
      // Add to sync queue if this is a local record (not from server)
      if (!trip.id.startsWith('server-')) {
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('trips'),
                recordId: Value(trip.id),
                operation: const Value('update'),
                payload: Value(jsonEncode({
                  'id': trip.id,
                  'vehicle_id': trip.vehicleId,
                  'start_location': trip.startLocation,
                  'destination': trip.destination,
                  'started_at': trip.startedAt.toIso8601String(),
                  'ended_at': trip.endedAt.toIso8601String(),
                  'distance_km': trip.distanceKm,
                  'start_odometer_km': trip.startOdometerKm,
                  'end_odometer_km': trip.endOdometerKm,
                  'fuel_consumed_liters': trip.fuelConsumedLiters,
                  'fuel_price_per_liter': trip.fuelPricePerLiter,
                  'notes': trip.notes,
                  'client_id': trip.clientId,
                })),
                createdAt: Value(DateTime.now()),
              ),
            );
      }
    });
    await _loadCache();
  }

  // A trip started by odometer stays open until it is finished, across app restarts. Kept in its own
  // small table (raw SQL) so the generated Drift schema does not change.
  Future<void> _ensureDraftTable() => _db.customStatement(
      'CREATE TABLE IF NOT EXISTS odometer_trip_draft (vehicle_id TEXT PRIMARY KEY, '
      'start_location TEXT NOT NULL, destination TEXT NOT NULL, started_at TEXT NOT NULL, '
      'start_odometer INTEGER NOT NULL)');

  Future<OdometerTripDraft?> activeOdometerTrip(String vehicleId) async {
    await _ensureDraftTable();
    final rows = await _db.customSelect(
      'SELECT * FROM odometer_trip_draft WHERE vehicle_id = ?',
      variables: [Variable.withString(vehicleId)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    final started = DateTime.tryParse(r.read<String>('started_at'));
    if (started == null) return null;
    return OdometerTripDraft(
      vehicleId: vehicleId,
      startLocation: r.read<String>('start_location'),
      destination: r.read<String>('destination'),
      startedAt: started.toLocal(),
      startOdometerKm: r.read<int>('start_odometer'),
    );
  }

  Future<void> startOdometerTrip(OdometerTripDraft d) async {
    await _ensureDraftTable();
    await _db.customStatement(
      'INSERT OR REPLACE INTO odometer_trip_draft '
      '(vehicle_id, start_location, destination, started_at, start_odometer) VALUES (?, ?, ?, ?, ?)',
      [d.vehicleId, d.startLocation, d.destination,
        d.startedAt.toUtc().toIso8601String(), d.startOdometerKm],
    );
  }

  Future<void> discardOdometerTrip(String vehicleId) async {
    await _ensureDraftTable();
    await _db.customStatement(
        'DELETE FROM odometer_trip_draft WHERE vehicle_id = ?', [vehicleId]);
  }

  /// Completes the open odometer trip: saves the trip (queued for sync) and closes the draft.
  Future<domain.Trip> finishOdometerTripFor(
      OdometerTripDraft draft, int endOdometerKm) async {
    final trip = finishOdometerTrip(draft, endOdometerKm, DateTime.now());
    await addTrip(trip);
    await discardOdometerTrip(draft.vehicleId);
    return trip;
  }

  /// Last odometer reading we know for a vehicle (from its latest trip), to pre-fill the next start.
  int? lastKnownOdometer(String vehicleId) {
    final mine = _cache.where((t) => t.vehicleId == vehicleId).toList()
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    for (final t in mine) {
      if (t.endOdometerKm != null) return t.endOdometerKm;
    }
    return null;
  }

  /// Adds a new trip.
  Future<void> addTrip(domain.Trip trip) async {
    await _initialized;
    if (trip.vehicleId == domain.unknownVehicleId) await ensureUnknownVehicleRow(_db);
    await _db.transaction(() async {
      await _db.into(_db.trips).insert(_tripCompanion(trip));
      // Add to sync queue for new local records
      await _db.into(_db.syncQueue).insert(
            SyncQueueCompanion(
              targetTable: const Value('trips'),
              recordId: Value(trip.id),
              operation: const Value('create'),
              payload: Value(jsonEncode({
                'id': trip.id,
                'vehicle_id': trip.vehicleId,
                'start_location': trip.startLocation,
                'destination': trip.destination,
                'started_at': trip.startedAt.toIso8601String(),
                'ended_at': trip.endedAt.toIso8601String(),
                'distance_km': trip.distanceKm,
                'start_odometer_km': trip.startOdometerKm,
                'end_odometer_km': trip.endOdometerKm,
                'fuel_consumed_liters': trip.fuelConsumedLiters,
                'fuel_price_per_liter': trip.fuelPricePerLiter,
                'notes': trip.notes,
                'client_id': trip.clientId,
              })),
              createdAt: Value(DateTime.now()),
            ),
          );
    });
    await _loadCache();
  }

  /// Removes a trip by id.
  Future<void> removeTrip(String id) async {
    await _initialized;
    await _db.transaction(() async {
      await _db.customStatement('DELETE FROM trips WHERE id = ?', [id]);
      // Add to sync queue for deleted records (if local)
      if (!id.startsWith('server-')) {
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('trips'),
                recordId: Value(id),
                operation: const Value('delete'),
                payload: Value(jsonEncode({'id': id})),
                createdAt: Value(DateTime.now()),
              ),
            );
      }
    });
    await _loadCache();
  }
}
