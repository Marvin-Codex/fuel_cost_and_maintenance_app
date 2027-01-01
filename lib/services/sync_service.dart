import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;
import 'package:drift/drift.dart';

import '../services/local_fuel_store.dart';
import '../services/local_gps_store.dart';
import '../services/local_maintenance_store.dart';
import '../services/local_trip_store.dart';
import '../services/local_vehicle_store.dart';
import '../database/app_database.dart' show AppDatabase;
import '../models/fuel_record.dart' as model;
import '../models/maintenance_record.dart' as model;
import '../models/trip.dart' as model;
import '../models/vehicle.dart' as model;
import 'api_service.dart';
import 'record_ids.dart';
import 'vehicle_photos.dart';
import 'trip_fuel_links.dart';

class SyncService {
  SyncService(this.api, this.db);

  final ApiService api;
  final AppDatabase db;
  TripFuelLinks? _links;

  /// Vehicles made offline that the server refused because of the package. They stay on the
  /// phone and in the queue, and upload by themselves after an upgrade or when a slot frees up.
  int planBlockedVehicles = 0;

  /// What went wrong in the last run, in plain words ("Vehicles (update): HTTP 400 - name: ...").
  /// Being offline is not a problem and never appears here.
  final List<String> problems = [];

  static bool _isNetwork(Object e) =>
      e is SocketException || e is TimeoutException || e is http.ClientException;

  void _note(String what, Object e) {
    if (_isNetwork(e)) return;
    final text = e.toString();
    problems.add('$what: ${text.length > 140 ? '${text.substring(0, 140)}…' : text}');
  }

  Future<void> sync({
    required void Function(Map<String, dynamic>) onAccess,
    required LocalVehicleStore vehicleStore,
    required LocalFuelStore fuelStore,
    required LocalTripStore tripStore,
    required LocalGpsStore gpsStore,
    required LocalMaintenanceStore maintenanceStore,
  }) async {
    final token = await api.getToken();
    if (token == null || token.isEmpty) return;
    problems.clear();

    // Access snapshot.
    try {
      final snapshot = await api.getAccess();
      if (snapshot != null) {
        final active = snapshot['active_workspace']?.toString();
        if (active != null) api.setActiveWorkspace(active);
        onAccess(snapshot);
      }
    } catch (e) {
      _note('Access', e);
    }

    // Pull vehicles.
    try {
      api.lastFailure = null;
      final rows = await api.listVehicles(includeInactive: true);
      if (api.lastFailure != null) problems.add('Vehicles (download): ${api.lastFailure}');
      final existingVehicles = vehicleStore.vehicles;
      final existingById = {
        for (final vehicle in existingVehicles) vehicle.id: vehicle
      };
      for (final row in rows) {
        try {
        final id = row['id']?.toString();
        if (id == null) continue;
        final isActive = row['is_active'] != false;
        var existing = existingById[id];
        // The server remembers the id this phone gave a vehicle: adopt the server's id.
        final clientId = row['client_id']?.toString() ?? '';
        if (existing == null && clientId.isNotEmpty && existingById.containsKey(clientId)) {
          await vehicleStore.rekeyVehicle(clientId, id);
          await VehiclePhotos.instance.rekey(clientId, id);
          existingById.remove(clientId);
          existing = vehicleStore.vehicles.where((v) => v.id == id).firstOrNull;
          if (existing != null) existingById[id] = existing;
        }
        final plate = row['license_plate']?.toString();
        final serverKm = int.tryParse('${row['odometer_km']}');
        final serverConfirmed = int.tryParse('${row['odometer_confirmed_km']}');
        if (serverKm != null && serverConfirmed != null) {
          await vehicleStore.applyServerOdometer(id, serverKm, serverConfirmed, null);
        }
        final year = (row['year'] is int)
            ? row['year'] as int
            : int.tryParse('${row['year']}');
        final tank = double.tryParse('${row['tank_capacity_liters']}');
        final consumption = double.tryParse('${row['combined_fuel_consumption_l_100km']}');
        final seats = int.tryParse('${row['seats']}');
        final cc = int.tryParse('${row['engine_capacity_cc']}');
        if (existing != null) {
          // The server (web) is the source of truth unless this phone has an unsent edit.
          final unsent = await vehicleStore.hasPendingSync(id);
          if (!unsent) {
            await vehicleStore.applyServerDetails(
              id,
              name: (row['name'] ?? '').toString(),
              manufacturer: (row['make'] ?? '').toString(),
              model: (row['model'] ?? '').toString(),
              year: year,
              fuelType: row['fuel_type']?.toString(),
              tankCapacityLitres: tank,
              seatingCapacity: seats,
              type: (row['vehicle_type'] ?? '').toString().isEmpty
                  ? null
                  : _typeFromServer(row['vehicle_type']?.toString(), null).name,
            );
            if (existing.isActive != isActive) {
              await vehicleStore.setVehicleActive(id, isActive, queue: false);
            }
            if (plate != null && plate.isNotEmpty && existing.licensePlate != plate) {
              await vehicleStore.setPlate(id, plate);
            }
          }
          continue;
        }
        final v = model.Vehicle(
          id: id,
          name: (row['name'] ?? '').toString(),
          type: _typeFromServer(row['vehicle_type']?.toString(), row['body_type']?.toString()),
          manufacturer: (row['make'] ?? '').toString(),
          model: (row['model'] ?? '').toString(),
          year: year ?? 2024,
          engine: cc == null ? '' : '$cc cc',
          fuelType: (row['fuel_type'] ?? 'petrol').toString(),
          tankCapacityLitres: tank ?? 50,
          referenceConsumption: consumption ?? 6.7,
          seatingCapacity: seats,
          isActive: isActive,
          licensePlate: plate,
        );
        await vehicleStore.upsertVehicle(v, queue: false);
        existingById[id] = v;
        } catch (e) {
          // One bad row must not stop the rest from syncing.
          _note('Vehicles (download)', e);
        }
      }
    } catch (e) {
      _note('Vehicles (download)', e);
    }

    // Pull fuel records (all pages), merging with what is on this phone.
    try {
      api.lastFailure = null;
      await _pullFuel(fuelStore);
      if (api.lastFailure != null) problems.add('Fuel (download): ${api.lastFailure}');
    } catch (e) {
      _note('Fuel (download)', e);
    }

    // Pull trips.
    try {
      api.lastFailure = null;
      final rows = await api.listTrips();
      if (api.lastFailure != null) problems.add('Trips (download): ${api.lastFailure}');
      final existingTrips = tripStore.trips;
      final existingTripIds = existingTrips.map((t) => t.id).toSet();
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || existingTripIds.contains(id)) continue;
        await tripStore.upsertTrip(model.Trip.fromJson(id, row));
        existingTripIds.add(id);
      }
    } catch (e) {
      _note('Trips (download)', e);
    }

    // Pull maintenance records (all pages).
    try {
      api.lastFailure = null;
      await _pullMaintenance(maintenanceStore);
      if (api.lastFailure != null) problems.add('Maintenance (download): ${api.lastFailure}');
    } catch (e) {
      _note('Maintenance (download)', e);
    }

    // Process SyncQueue - push pending changes to server
    await _processSyncQueue(
      vehicleStore: vehicleStore,
      fuelStore: fuelStore,
      tripStore: tripStore,
      gpsStore: gpsStore,
      maintenanceStore: maintenanceStore,
    );
  }

  Future<void> _processSyncQueue({
    required LocalVehicleStore vehicleStore,
    required LocalFuelStore fuelStore,
    required LocalTripStore tripStore,
    required LocalGpsStore gpsStore,
    required LocalMaintenanceStore maintenanceStore,
  }) async {
    _links = TripFuelLinks(vehicleStore);
    planBlockedVehicles = 0;
    // Get pending items from sync queue, ordered by creation time
    final pendingItems = await (db.select(db.syncQueue)
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();

    for (final queued in pendingItems) {
      // Re-read: an earlier step (a vehicle getting its server id) may have rewritten it.
      final item = await (db.select(db.syncQueue)..where((row) => row.id.equals(queued.id)))
          .getSingleOrNull();
      if (item == null) continue;
      final tableName = item.targetTable;
      final operation = item.operation;
      final payload = jsonDecode(item.payload);
      final recordId = item.recordId;

      api.lastFailure = null;
      try {
        bool success = false;

        switch (tableName) {
          case 'vehicles':
            success = await _syncVehicle(vehicleStore, payload, operation, recordId);
            break;
          case 'fuel_records':
            final fuelVehicle = vehicleStore.vehicles
                .where((v) => v.id == payload['vehicle_id']?.toString())
                .firstOrNull;
            success = await _syncFuelRecord(fuelStore, payload, operation, recordId,
                fuelType: _serverFuelType(fuelVehicle?.fuelType));
            break;
          case 'trips':
            success = await _syncTrip(payload, operation, recordId);
            break;
          case 'gps_points':
            success = await _syncGpsPoints(payload, operation, recordId);
            break;
          case 'maintenance_records':
            success = await _syncMaintenanceRecord(
                maintenanceStore, payload, operation, recordId);
            break;
          case 'odometer_readings':
            success = await api.confirmOdometer(
                payload['vehicle_id'].toString(), (payload['reading'] as num).toInt());
            break;
        }

        if (success) {
          // Remove from sync queue on success
          await (db.delete(db.syncQueue)..where((row) => row.id.equals(item.id))).go();
        } else if (api.lastFailure != null) {
          // The server answered and refused: say why (offline just retries quietly).
          problems.add('${_label(tableName)} ($operation): ${api.lastFailure}');
        }
      } catch (e) {
        // The item stays in the queue and is retried; a real error is reported, being offline is not.
        _note('${_label(tableName)} ($operation)', e);
      }
    }
    await _attachFuelToTrips(vehicleStore);
  }

  static String _label(String table) => switch (table) {
        'vehicles' => 'Vehicle',
        'fuel_records' => 'Fuel record',
        'trips' => 'Trip',
        'gps_points' => 'Trip route',
        'maintenance_records' => 'Service record',
        'odometer_readings' => 'Odometer',
        _ => table,
      };

  /// Attaches refills logged for a trip once the trip itself is on the server. The server finds
  /// the trip by the client id the phone gave it, and silently ignores one it has not seen, so
  /// this only runs when no trip upload is still waiting.
  Future<void> _attachFuelToTrips(LocalVehicleStore vehicleStore) async {
    final links = TripFuelLinks(vehicleStore);
    final pending = await links.all();
    if (pending.isEmpty) return;
    final waiting = await (db.select(db.syncQueue)
          ..where((row) => row.targetTable.equals('trips')))
        .get();
    if (waiting.isNotEmpty) return;
    for (final entry in pending.entries) {
      // Only a refill already on the server (a uuid it has been re-keyed to) can be patched.
      if (!isUuid(entry.key)) continue;
      final stillQueued = await (db.select(db.syncQueue)
            ..where((row) => row.recordId.equals(entry.key)))
          .get();
      if (stillQueued.isNotEmpty) continue;
      try {
        final status = await api.updateFuelStatus(
            entry.key, {'trip_client_id': entry.value});
        if ((status >= 200 && status < 300) || status == 404 || status == 400) {
          await links.remove(entry.key);
        }
      } catch (_) {
        // Retry on the next sync.
      }
    }
  }

  /// The fields the server knows, from what the phone stores. Tank size is only sent when the
  /// vehicle is first created, so a vehicle pulled from the server never has its real tank
  /// size overwritten by the phone's default.
  Map<String, dynamic> _vehicleBody(Map<String, dynamic> p, {required bool create}) => {
        // Only fields the queued change actually carries: a bare "is_active" toggle must not
        // blank the name (the server would refuse it and the change would retry forever).
        if (p.containsKey('name') && p['name'] != null) 'name': p['name'],
        if (p.containsKey('manufacturer')) 'make': p['manufacturer'] ?? '',
        if (p.containsKey('model')) 'model': p['model'] ?? '',
        if (p['year'] != null) 'year': p['year'],
        if (p.containsKey('fuel_type') || create)
          'fuel_type': _serverFuelType(p['fuel_type']?.toString()),
        if (p['license_plate'] != null && '${p['license_plate']}'.isNotEmpty)
          'license_plate': p['license_plate'],
        if (p['seating_capacity'] != null) 'seats': p['seating_capacity'],
        if (p['type'] != null) 'vehicle_type': p['type'],
        if (_bodyTypeFor('${p['type']}') != null) 'body_type': _bodyTypeFor('${p['type']}'),
        if (create && p['tank_capacity_litres'] != null)
          'tank_capacity_liters': p['tank_capacity_litres'],
        if (p['is_active'] != null) 'is_active': p['is_active'],
      };

  /// The server's body type for a phone vehicle type (bikes/trucks have no exact match).
  /// Cars return null so a web-chosen body type (hatchback, wagon…) is never overwritten.
  static String? _bodyTypeFor(String type) => switch (type) {
        'suv' => 'suv',
        'van' => 'van',
        'pickup' => 'pickup',
        'bus' => 'bus',
        'car' || 'null' => null,
        _ => 'other',
      };

  /// The phone vehicle type: the explicit type when the server has one, else from the body type.
  static model.VehicleType _typeFromServer(String? type, String? body) {
    for (final t in model.VehicleType.values) {
      if (t.name == type) return t;
    }
    return _typeFromBody(body);
  }

  /// The phone vehicle type for a server body type.
  static model.VehicleType _typeFromBody(String? body) => switch (body) {
        'suv' || 'crossover' => model.VehicleType.suv,
        'van' => model.VehicleType.van,
        'pickup' => model.VehicleType.pickup,
        'bus' => model.VehicleType.bus,
        'other' => model.VehicleType.utility,
        _ => model.VehicleType.car,
      };

  Future<bool> _syncVehicle(
    LocalVehicleStore vehicleStore,
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    switch (operation) {
      case 'create':
      case 'update':
        if (isUuid(recordId)) {
          // Already on the server: send the edit.
          return await api.updateVehicle(recordId, _vehicleBody(payload, create: false)) != null;
        }
        // Made on this phone: create it, tagged with the phone's id so a retry is recognised,
        // then adopt the id the server gave it.
        final response = await api.createVehicle({
          ..._vehicleBody(payload, create: true),
          'client_id': recordId,
        });
        if (response == null) {
          if (api.lastDeniedCode == 'limit_exceeded' || api.lastDeniedCode == 'plan_required') {
            planBlockedVehicles++;
          }
          return false;
        }
        final serverId = response['id']?.toString();
        if (serverId != null) {
          await vehicleStore.rekeyVehicle(recordId, serverId);
          await VehiclePhotos.instance.rekey(recordId, serverId);
        }
        return true;
      case 'delete':
        // Note: API may not have delete endpoint; skip or implement if available
        return true;
      default:
        return false;
    }
  }

  /// The server only accepts its own fuel type names; anything else is "other".
  static String _serverFuelType(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    const known = {'petrol', 'diesel', 'electric', 'hybrid', 'lpg', 'cng', 'other'};
    return value.isEmpty ? 'petrol' : (known.contains(value) ? value : 'other');
  }

  Future<bool> _syncFuelRecord(
    LocalFuelStore store,
    Map<String, dynamic> payload,
    String operation,
    String recordId, {
    String fuelType = 'petrol',
  }) async {
    final rawOdometer = (payload['odometer'] as num?)?.round();
    // 0 (or missing) means "not recorded".
    final odometer = rawOdometer == null || rawOdometer <= 0 ? null : rawOdometer;
    final body = <String, dynamic>{
      'vehicle': payload['vehicle_id'],
      'purchased_at': payload['filled_at'],
      'quantity_liters': (payload['litres'] as num?)?.toDouble() ?? 0,
      // The exact total paid; the server derives the unit price from it.
      'total_cost': (payload['cost'] as num?)?.toDouble() ?? 0,
      'odometer_km': odometer, // null clears it
      'fuel_type': fuelType,
      'station': (payload['station'] ?? '').toString(),
      'receipt_reference': (payload['receipt_reference'] ?? '').toString(),
      'notes': (payload['notes'] ?? '').toString(),
    };
    switch (operation) {
      case 'update':
        if (isUuid(recordId)) {
          final status = await api.updateFuelStatus(recordId, body);
          // 2xx done; 404 the server no longer has it; 400 it refused the edit for good (the
          // next pull restores the server's version). Anything else: retry later.
          return (status >= 200 && status < 300) || status == 404 || status == 400;
        }
        continue create;
      create:
      case 'create':
        final createBody = {
          ...body,
          if (payload['client_id'] != null) 'client_id': payload['client_id'],
          'is_full_tank': false,
        };
        if (odometer == null) createBody.remove('odometer_km');
        final created = await api.createFuel(createBody);
        if (created == null) return false;
        final serverId = created['id']?.toString();
        if (serverId != null) {
          await store.rekey(recordId, serverId);
          await _links?.rekey(recordId, serverId);
        }
        return true;
      case 'delete':
        if (!isUuid(recordId)) return true;
        final status = await api.deleteFuelStatus(recordId);
        return (status >= 200 && status < 300) || status == 404;
      default:
        return false;
    }
  }

  Future<bool> _syncTrip(
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    switch (operation) {
      case 'create':
      case 'update':
        final created = await api.createTrip({
          if (payload['vehicle_id'] != model.unknownVehicleId) 'vehicle': payload['vehicle_id'],
          'start_location': payload['start_location'],
          'destination': payload['destination'],
          'started_at': payload['started_at'],
          'ended_at': payload['ended_at'],
          'distance_km': payload['distance_km'],
          'start_odometer_km': payload['start_odometer_km'],
          'end_odometer_km': payload['end_odometer_km'],
          'fuel_consumed_liters': payload['fuel_consumed_liters'],
          'fuel_price_per_liter': payload['fuel_price_per_liter'],
          'notes': payload['notes'],
          'client_id': payload['client_id'],
        });
        return created != null;
      case 'delete':
        // Note: API may not have delete endpoint
        return true;
      default:
        return false;
    }
  }

  Future<bool> _syncGpsPoints(
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    if (operation != 'create') return false;

    final tripId = payload['trip_id'] as String?;
    final points = (payload['points'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    if (tripId == null || points.isEmpty) return false;

    final result = await api.uploadGpsPoints(
      tripId: tripId,
      points: points,
    );

    return result != null && result['success'] == true;
  }

  Future<bool> _syncMaintenanceRecord(
    LocalMaintenanceStore store,
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    final body = <String, dynamic>{
      'vehicle': payload['vehicle_id'],
      'service_type': payload['service_type'],
      'service_date': payload['service_date']?.toString().split('T').first,
      'odometer_km': payload['odometer_km'],
      'cost': payload['cost'],
      'parts_replaced': payload['parts_replaced'],
      'technician': payload['technician'],
      'service_center': payload['service_center'],
      'notes': payload['notes'],
    };
    switch (operation) {
      case 'update':
        if (isUuid(recordId)) {
          final status = await api.updateMaintenanceStatus(recordId, body);
          return (status >= 200 && status < 300) || status == 404 || status == 400;
        }
        continue create;
      create:
      case 'create':
        final created = await api.createMaintenance({
          ...body,
          if (payload['client_id'] != null) 'client_id': payload['client_id'],
        });
        if (created == null) return false;
        final serverId = created['id']?.toString();
        if (serverId != null) await store.rekey(recordId, serverId);
        return true;
      case 'delete':
        if (!isUuid(recordId)) return true;
        final status = await api.deleteMaintenanceStatus(recordId);
        return (status >= 200 && status < 300) || status == 404;
      default:
        return false;
    }
  }

  // ---- pulling fuel and service records -------------------------------------------------

  bool _sameDay(DateTime? a, DateTime b) =>
      a != null && a.toLocal().year == b.year && a.toLocal().month == b.month && a.toLocal().day == b.day;

  model.FuelRecord _fuelFromServer(String id, Map<String, dynamic> row) => model.FuelRecord(
        id: id,
        vehicleId: (row['vehicle'] ?? '').toString(),
        litres: double.tryParse('${row['quantity_liters']}') ?? 0,
        cost: double.tryParse('${row['total_cost']}') ?? 0,
        odometer: double.tryParse('${row['odometer_km']}') ?? 0,
        filledAt: DateTime.tryParse('${row['purchased_at'] ?? row['date']}')?.toLocal(),
        station: (row['station'] ?? '').toString(),
        receiptReference: (row['receipt_reference'] ?? '').toString(),
        notes: (row['notes'] ?? '').toString(),
      );

  Future<void> _pullFuel(LocalFuelStore store) async {
    final rows = await api.listFuelAll();
    if (rows == null) return; // could not load: change nothing
    final local = {for (final r in store.records) r.id: r};
    final pending = await store.queue.pendingIds();
    final serverIds = <String>{};
    for (final row in rows) {
      final id = row['id']?.toString();
      if (id == null) continue;
      serverIds.add(id);
      if (pending.contains(id)) continue; // a change of ours is still on its way
      final incoming = _fuelFromServer(id, row);
      final existing = local[id];
      if (existing != null) {
        if (existing.litres != incoming.litres ||
            existing.cost != incoming.cost ||
            existing.odometer != incoming.odometer ||
            existing.vehicleId != incoming.vehicleId ||
            existing.station != incoming.station ||
            existing.receiptReference != incoming.receiptReference ||
            existing.notes != incoming.notes ||
            existing.filledAt != incoming.filledAt) {
          await store.saveFromServer(incoming);
        }
        continue;
      }
      // Our own record, uploaded earlier: same record under its new server id.
      final clientId = row['client_id']?.toString();
      if (clientId != null && local.containsKey(clientId) && !serverIds.contains(clientId)) {
        await store.rekey(clientId, id);
        await store.saveFromServer(incoming);
        local.remove(clientId);
        continue;
      }
      // Records made before ids were shared: match on vehicle, litres and day.
      final legacy = local.values.where((r) =>
          !isUuid(r.id) &&
          r.vehicleId == incoming.vehicleId &&
          (r.litres - incoming.litres).abs() < 0.05 &&
          incoming.filledAt != null &&
          _sameDay(r.filledAt, incoming.filledAt!.toLocal()));
      if (legacy.isNotEmpty) {
        final old = legacy.first;
        await store.rekey(old.id, id);
        await store.saveFromServer(incoming);
        local.remove(old.id);
        continue;
      }
      await store.saveFromServer(incoming);
    }
    // Deleted elsewhere (e.g. on the web): drop what we hold that the server no longer has.
    for (final r in local.values) {
      if (isUuid(r.id) && !serverIds.contains(r.id) && !pending.contains(r.id)) {
        await store.removeLocal(r.id);
      }
    }
  }

  Future<void> _pullMaintenance(LocalMaintenanceStore store) async {
    final rows = await api.listMaintenanceAll();
    if (rows == null) return;
    final local = {for (final r in store.records) r.id: r};
    final pending = await store.queue.pendingIds();
    final serverIds = <String>{};
    bool same(model.MaintenanceRecord a, model.MaintenanceRecord b) =>
        a.vehicleId == b.vehicleId &&
        a.serviceType == b.serviceType &&
        a.odometerKm == b.odometerKm &&
        a.cost == b.cost &&
        a.notes == b.notes &&
        a.technician == b.technician &&
        a.serviceCenter == b.serviceCenter &&
        a.serviceDate.year == b.serviceDate.year &&
        a.serviceDate.month == b.serviceDate.month &&
        a.serviceDate.day == b.serviceDate.day &&
        a.partsReplaced.join('|') == b.partsReplaced.join('|');
    for (final row in rows) {
      final id = row['id']?.toString();
      if (id == null) continue;
      serverIds.add(id);
      if (pending.contains(id)) continue;
      final incoming = model.MaintenanceRecord.fromJson(id, row);
      final existing = local[id];
      if (existing != null) {
        if (!same(existing, incoming)) await store.saveFromServer(incoming);
        continue;
      }
      final clientId = row['client_id']?.toString();
      if (clientId != null && local.containsKey(clientId) && !serverIds.contains(clientId)) {
        await store.rekey(clientId, id);
        await store.saveFromServer(incoming);
        local.remove(clientId);
        continue;
      }
      final legacy = local.values.where((r) =>
          !isUuid(r.id) &&
          r.vehicleId == incoming.vehicleId &&
          r.serviceType.toLowerCase() == incoming.serviceType.toLowerCase() &&
          r.serviceDate.year == incoming.serviceDate.year &&
          r.serviceDate.month == incoming.serviceDate.month &&
          r.serviceDate.day == incoming.serviceDate.day);
      if (legacy.isNotEmpty) {
        final old = legacy.first;
        await store.rekey(old.id, id);
        await store.saveFromServer(incoming);
        local.remove(old.id);
        continue;
      }
      await store.saveFromServer(incoming);
    }
    for (final r in local.values) {
      if (isUuid(r.id) && !serverIds.contains(r.id) && !pending.contains(r.id)) {
        await store.removeLocal(r.id);
      }
    }
  }

  /// Get count of pending sync items for UI indicator
  Future<int> getPendingSyncCount() async {
    try {
      final result = await db.customSelect('SELECT COUNT(*) as count FROM sync_queue').getSingle();
      return result.read<int>('count');
    } catch (_) {
      return 0;
    }
  }
}