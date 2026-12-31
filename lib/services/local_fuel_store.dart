import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/fuel_record.dart' as domain;
import 'record_ids.dart';
import 'record_queue.dart';

/// Drift-backed persistent store for fuel records. New records get a UUID that is also sent to
/// the server as `client_id`; edits and deletes are queued for upload (see [RecordQueue]).
class LocalFuelStore {
  LocalFuelStore(this._db)
      : _initialized = Future<void>.value(),
        queue = RecordQueue(_db, 'fuel_records');

  final AppDatabase _db;
  final Future<void> _initialized;
  final List<domain.FuelRecord> _cache = [];
  final RecordQueue queue;

  Future<void> _loadCache() async {
    await _initialized;
    final rows = await _db.select(_db.fuelRecords).get();
    _cache
      ..clear()
      ..addAll(rows.map(_fuelFromRow));
  }

  /// Loads fuel records from the database into the synchronous cache. Call
  /// once after construction (e.g. in `State.initState`) before reading
  /// `records`.
  Future<void> load() => _loadCache();

  domain.FuelRecord _fuelFromRow(FuelRecord row) => domain.FuelRecord(
        id: row.id,
        vehicleId: row.vehicleId,
        litres: row.litres,
        cost: row.cost,
        odometer: row.odometer,
        filledAt: row.filledAt,
        station: row.station,
        receiptReference: row.receiptReference,
        notes: row.notes,
      );

  FuelRecordsCompanion _fuelCompanion(domain.FuelRecord record) =>
      FuelRecordsCompanion(
        id: Value(record.id),
        vehicleId: Value(record.vehicleId),
        litres: Value(record.litres),
        cost: Value(record.cost),
        odometer: Value(record.odometer),
        filledAt: Value(record.filledAt ?? DateTime.now()),
        station: Value(record.station),
        receiptReference: Value(record.receiptReference),
        notes: Value(record.notes),
      );

  Map<String, dynamic> _payload(domain.FuelRecord r) => {
        'id': r.id,
        if (isUuid(r.id)) 'client_id': r.id,
        'vehicle_id': r.vehicleId,
        'litres': r.litres,
        'cost': r.cost,
        // Optional: omitted when it was not recorded.
        'odometer': r.hasOdometer ? r.odometer : null,
        'filled_at': (r.filledAt ?? DateTime.now()).toIso8601String(),
        'station': r.station,
        'receipt_reference': r.receiptReference,
        'notes': r.notes,
      };

  /// Returns all fuel records (synchronous cache). Call `load()` first.
  List<domain.FuelRecord> get records => List.unmodifiable(_cache);

  /// Returns all fuel records from the database (async, always fresh).
  Future<List<domain.FuelRecord>> get recordsAsync async {
    await _initialized;
    final rows = await _db.select(_db.fuelRecords).get();
    return rows.map(_fuelFromRow).toList();
  }

  static bool _valid(double litres, double cost, double odometer) =>
      litres.isFinite &&
      litres > 0 &&
      cost.isFinite &&
      cost >= 0 &&
      odometer.isFinite &&
      odometer >= 0;

  /// Adds a new fuel record. [odometer] is optional. Returns the saved record, or null if the
  /// values are not valid.
  Future<domain.FuelRecord?> addRecord({
    required String vehicleId,
    required double litres,
    required double cost,
    double? odometer,
    DateTime? filledAt,
    String station = '',
    String receiptReference = '',
    String notes = '',
  }) async {
    await _initialized;
    if (!_valid(litres, cost, odometer ?? 0)) return null;
    final record = domain.FuelRecord(
      id: newUuid(),
      vehicleId: vehicleId,
      litres: litres,
      cost: cost,
      odometer: odometer ?? 0,
      filledAt: filledAt ?? DateTime.now(),
      station: station,
      receiptReference: receiptReference,
      notes: notes,
    );
    await _db.transaction(() async {
      await _db.into(_db.fuelRecords).insert(_fuelCompanion(record));
      await queue.enqueueCreate(record.id, _payload(record));
    });
    await _loadCache();
    return record;
  }

  /// Saves an edit locally and queues it for upload.
  Future<bool> updateRecord(domain.FuelRecord record) async {
    await _initialized;
    if (!_valid(record.litres, record.cost, record.odometer)) return false;
    await _db.transaction(() async {
      await _db.into(_db.fuelRecords).insert(_fuelCompanion(record),
          mode: InsertMode.replace);
      await queue.enqueueUpdate(record.id, _payload(record));
    });
    await _loadCache();
    return true;
  }

  /// Deletes locally; the server is told on the next sync if it ever had the record.
  Future<void> deleteRecord(String id) async {
    await _initialized;
    await _db.transaction(() async {
      await (_db.delete(_db.fuelRecords)..where((r) => r.id.equals(id))).go();
      await queue.enqueueDelete(id);
    });
    await _loadCache();
  }

  /// Stores a record as the server has it: nothing is queued.
  Future<void> saveFromServer(domain.FuelRecord record) async {
    await _initialized;
    await _db.into(_db.fuelRecords).insert(_fuelCompanion(record),
        mode: InsertMode.replace);
    await _loadCache();
  }

  /// Removes a record the server no longer has: nothing is queued.
  Future<void> removeLocal(String id) async {
    await _initialized;
    await (_db.delete(_db.fuelRecords)..where((r) => r.id.equals(id))).go();
    await _loadCache();
  }

  /// A record that was uploaded now has its server id.
  Future<void> rekey(String oldId, String newId) async {
    await _initialized;
    if (oldId == newId) return;
    await _db.transaction(() async {
      await (_db.update(_db.fuelRecords)..where((r) => r.id.equals(oldId)))
          .write(FuelRecordsCompanion(id: Value(newId)));
      await queue.rekey(oldId, newId);
    });
    await _loadCache();
  }

  /// Compatibility: pulled records are stored without queueing an upload.
  Future<void> upsertRecord(domain.FuelRecord record) => saveFromServer(record);
}
