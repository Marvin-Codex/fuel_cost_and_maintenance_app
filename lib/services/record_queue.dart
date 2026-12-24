import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// The pending-upload queue for one table, with the rules that keep edits and deletes sane:
/// an edit of a record that has not reached the server yet rewrites its pending create; a delete
/// of such a record just drops it; otherwise the change is queued once.
class RecordQueue {
  RecordQueue(this._db, this.table);

  final AppDatabase _db;
  final String table;

  Future<List<SyncQueueData>> _rows(String recordId) => (_db.select(_db.syncQueue)
        ..where((r) => r.targetTable.equals(table) & r.recordId.equals(recordId))
        ..orderBy([(r) => OrderingTerm.asc(r.id)]))
      .get();

  Future<bool> hasPending(String recordId) async => (await _rows(recordId)).isNotEmpty;

  Future<bool> hasPendingCreate(String recordId) async =>
      (await _rows(recordId)).any((r) => r.operation == 'create');

  Future<bool> hasPendingDelete(String recordId) async =>
      (await _rows(recordId)).any((r) => r.operation == 'delete');

  Future<Set<String>> pendingIds() async {
    final rows = await (_db.select(_db.syncQueue)..where((r) => r.targetTable.equals(table))).get();
    return rows.map((r) => r.recordId).toSet();
  }

  Future<void> _insert(String operation, String recordId, Map<String, dynamic> payload) =>
      _db.into(_db.syncQueue).insert(SyncQueueCompanion(
            targetTable: Value(table),
            recordId: Value(recordId),
            operation: Value(operation),
            payload: Value(jsonEncode(payload)),
            createdAt: Value(DateTime.now()),
          ));

  Future<void> enqueueCreate(String recordId, Map<String, dynamic> payload) =>
      _insert('create', recordId, payload);

  /// Queue an edit: merged into a pending create/update when there is one.
  Future<void> enqueueUpdate(String recordId, Map<String, dynamic> payload) async {
    final rows = await _rows(recordId);
    final target = rows.where((r) => r.operation == 'create').firstOrNull ??
        rows.where((r) => r.operation == 'update').firstOrNull;
    if (target != null) {
      await (_db.update(_db.syncQueue)..where((r) => r.id.equals(target.id)))
          .write(SyncQueueCompanion(payload: Value(jsonEncode(payload))));
    } else {
      await _insert('update', recordId, payload);
    }
  }

  /// Queue a delete. Returns true when the server must be told (the record had been uploaded).
  Future<bool> enqueueDelete(String recordId) async {
    final rows = await _rows(recordId);
    final neverUploaded = rows.any((r) => r.operation == 'create');
    await (_db.delete(_db.syncQueue)
          ..where((r) => r.targetTable.equals(table) & r.recordId.equals(recordId)))
        .go();
    if (neverUploaded) return false;
    await _insert('delete', recordId, {'id': recordId});
    return true;
  }

  /// The record got its server id: later queued changes must target it.
  Future<void> rekey(String oldId, String newId) =>
      (_db.update(_db.syncQueue)
            ..where((r) => r.targetTable.equals(table) & r.recordId.equals(oldId)))
          .write(SyncQueueCompanion(recordId: Value(newId)));
}
