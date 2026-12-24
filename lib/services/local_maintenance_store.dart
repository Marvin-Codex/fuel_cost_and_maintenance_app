import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/maintenance_record.dart' as domain;
import 'record_ids.dart';
import 'record_queue.dart';

/// Drift-backed persistent store for maintenance records. All operations are
/// asynchronous and survive app restarts.
class LocalMaintenanceStore {
  LocalMaintenanceStore(this._db)
      : _initialized = Future<void>.value(),
        queue = RecordQueue(_db, 'maintenance_records');

  final AppDatabase _db;
  final Future<void> _initialized;
  final List<domain.MaintenanceRecord> _cache = [];
  final RecordQueue queue;

  Future<void> _loadCache() async {
    await _initialized;
    final rows = await _db.select(_db.maintenanceRecords).get();
    _cache
      ..clear()
      ..addAll(rows.map(_recordFromRow));
  }

  /// Loads maintenance records from the database into the synchronous cache.
  /// Call once after construction (e.g. in `State.initState`) before reading
  /// `records`.
  Future<void> load() => _loadCache();

  domain.MaintenanceRecord _recordFromRow(MaintenanceRecord row) =>
      domain.MaintenanceRecord(
        id: row.id,
        vehicleId: row.vehicleId,
        serviceType: row.serviceType,
        serviceDate: row.serviceDate,
        odometerKm: row.odometerKm,
        cost: row.cost,
        partsReplaced: (jsonDecode(row.partsReplaced) as List?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        technician: row.technician,
        serviceCenter: row.serviceCenter,
        notes: row.notes,
      );

  MaintenanceRecordsCompanion _recordCompanion(
      domain.MaintenanceRecord record) =>
      MaintenanceRecordsCompanion(
        id: Value(record.id),
        vehicleId: Value(record.vehicleId),
        serviceType: Value(record.serviceType),
        serviceDate: Value(record.serviceDate),
        odometerKm: Value(record.odometerKm),
        cost: Value(record.cost),
        partsReplaced: Value(jsonEncode(record.partsReplaced)),
        technician: Value(record.technician),
        serviceCenter: Value(record.serviceCenter),
        notes: Value(record.notes),
      );

  /// Returns all maintenance records (synchronous cache). Call `load()` first.
  List<domain.MaintenanceRecord> get records => List.unmodifiable(_cache);

  /// Returns all maintenance records from the database (async, always fresh).
  Future<List<domain.MaintenanceRecord>> get recordsAsync async {
    await _initialized;
    final rows = await _db.select(_db.maintenanceRecords).get();
    return rows.map(_recordFromRow).toList();
  }

  Map<String, dynamic> _payload(domain.MaintenanceRecord record) => {
        'id': record.id,
        if (isUuid(record.id)) 'client_id': record.id,
        'vehicle_id': record.vehicleId,
        'service_type': record.serviceType,
        'service_date': record.serviceDate.toIso8601String(),
        'odometer_km': record.odometerKm,
        'cost': record.cost,
        'parts_replaced': record.partsReplaced,
        'technician': record.technician,
        'service_center': record.serviceCenter,
        'notes': record.notes,
      };

  /// Adds a new record locally and queues it for upload. Pass a record whose id came from
  /// [newUuid] (see [newId]).
  Future<void> addRecord(domain.MaintenanceRecord record) async {
    await _initialized;
    await _db.transaction(() async {
      await _db.into(_db.maintenanceRecords).insert(_recordCompanion(record));
      await queue.enqueueCreate(record.id, _payload(record));
    });
    await _loadCache();
  }

  static String newId() => newUuid();

  /// Saves an edit locally and queues it for upload.
  Future<void> updateRecord(domain.MaintenanceRecord record) async {
    await _initialized;
    await _db.transaction(() async {
      await _db.into(_db.maintenanceRecords).insert(_recordCompanion(record),
          mode: InsertMode.replace);
      await queue.enqueueUpdate(record.id, _payload(record));
    });
    await _loadCache();
  }

  /// Deletes locally; the server is told on the next sync if it ever had the record.
  Future<void> deleteRecord(String id) async {
    await _initialized;
    await _db.transaction(() async {
      await (_db.delete(_db.maintenanceRecords)..where((r) => r.id.equals(id))).go();
      await queue.enqueueDelete(id);
    });
    await _loadCache();
  }

  /// Stores a record as the server has it: nothing is queued.
  Future<void> saveFromServer(domain.MaintenanceRecord record) async {
    await _initialized;
    await _db.into(_db.maintenanceRecords).insert(_recordCompanion(record),
        mode: InsertMode.replace);
    await _loadCache();
  }

  /// Removes a record the server no longer has: nothing is queued.
  Future<void> removeLocal(String id) async {
    await _initialized;
    await (_db.delete(_db.maintenanceRecords)..where((r) => r.id.equals(id))).go();
    await _loadCache();
  }

  /// A record that was uploaded now has its server id.
  Future<void> rekey(String oldId, String newId) async {
    await _initialized;
    if (oldId == newId) return;
    await _db.transaction(() async {
      await (_db.update(_db.maintenanceRecords)..where((r) => r.id.equals(oldId)))
          .write(MaintenanceRecordsCompanion(id: Value(newId)));
      await queue.rekey(oldId, newId);
    });
    await _loadCache();
  }

  /// Compatibility: pulled records are stored without queueing an upload.
  Future<void> upsertRecord(domain.MaintenanceRecord record) => saveFromServer(record);
}
