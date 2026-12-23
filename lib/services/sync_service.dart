import 'dart:convert';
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

class SyncService {
  SyncService(this.api, this.db);

  final ApiService api;
  final AppDatabase db;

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

    // Access snapshot.
    try {
      final snapshot = await api.getAccess();
      if (snapshot != null) {
        final active = snapshot['active_workspace']?.toString();
        if (active != null) api.setActiveWorkspace(active);
        onAccess(snapshot);
      }
    } catch (_) {
      // Keep last known rights.
    }

    // Pull vehicles.
    try {
      final rows = await api.listVehicles(includeInactive: true);
      final existingVehicles = vehicleStore.vehicles;
      final existingById = {
        for (final vehicle in existingVehicles) vehicle.id: vehicle
      };
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null) continue;
        final isActive = row['is_active'] != false;
        final existing = existingById[id];
        final plate = row['license_plate']?.toString();
        final serverKm = int.tryParse('${row['odometer_km']}');
        final serverConfirmed = int.tryParse('${row['odometer_confirmed_km']}');
        if (serverKm != null && serverConfirmed != null) {
          await vehicleStore.applyServerOdometer(id, serverKm, serverConfirmed, null);
        }
        if (existing != null) {
          if (existing.isActive != isActive) {
            await vehicleStore.setVehicleActive(id, isActive);
          }
          if (plate != null && plate.isNotEmpty && existing.licensePlate != plate) {
            await vehicleStore.setPlate(id, plate);
          }
          continue;
        }
        final v = model.Vehicle(
          id: id,
          name: (row['name'] ?? '').toString(),
          type: model.VehicleType.car,
          manufacturer: (row['make'] ?? '').toString(),
          model: (row['model'] ?? '').toString(),
          year: (row['year'] is int)
              ? row['year'] as int
              : int.tryParse('${row['year']}') ?? 2024,
          engine: '',
          fuelType: (row['fuel_type'] ?? 'petrol').toString(),
          tankCapacityLitres: 50,
          referenceConsumption: 6.7,
          isActive: isActive,
          licensePlate: plate,
        );
        await vehicleStore.upsertVehicle(v);
        existingById[id] = v;
      }
    } catch (_) {
      // Offline: keep local data.
    }

    // Pull fuel records.
    try {
      final rows = await api.listFuel();
      final existingFuel = fuelStore.records;
      final existingFuelIds = existingFuel.map((r) => r.id).toSet();
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || existingFuelIds.contains(id)) continue;
        final r = model.FuelRecord(
          id: id,
          vehicleId: (row['vehicle'] ?? '').toString(),
          litres: double.tryParse('${row['quantity_liters']}') ?? 0,
          cost: double.tryParse('${row['total_cost']}') ?? 0,
          odometer: double.tryParse('${row['odometer_km']}') ?? 0,
          filledAt: DateTime.tryParse('${row['date']}')?.toLocal(),
        );
        await fuelStore.upsertRecord(r);
        existingFuelIds.add(id);
      }
    } catch (_) {
      // Offline: keep local data.
    }

    // Pull trips.
    try {
      final rows = await api.listTrips();
      final existingTrips = tripStore.trips;
      final existingTripIds = existingTrips.map((t) => t.id).toSet();
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || existingTripIds.contains(id)) continue;
        await tripStore.upsertTrip(model.Trip.fromJson(id, row));
        existingTripIds.add(id);
      }
    } catch (_) {
      // Offline: keep local data.
    }

    // Pull maintenance records.
    try {
      final rows = await api.listMaintenance();
      final existingMaintenance = maintenanceStore.records;
      final existingMaintenanceIds =
          existingMaintenance.map((r) => r.id).toSet();
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || existingMaintenanceIds.contains(id)) continue;
        await maintenanceStore
            .upsertRecord(model.MaintenanceRecord.fromJson(id, row));
        existingMaintenanceIds.add(id);
      }
    } catch (_) {
      // Offline: keep local data.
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
    // Get pending items from sync queue, ordered by creation time
    final pendingItems = await (db.select(db.syncQueue)
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();

    for (final item in pendingItems) {
      final tableName = item.targetTable;
      final operation = item.operation;
      final payload = jsonDecode(item.payload);
      final recordId = item.recordId;

      try {
        bool success = false;

        switch (tableName) {
          case 'vehicles':
            success = await _syncVehicle(payload, operation, recordId);
            break;
          case 'fuel_records':
            success = await _syncFuelRecord(payload, operation, recordId);
            break;
          case 'trips':
            success = await _syncTrip(payload, operation, recordId);
            break;
          case 'gps_points':
            success = await _syncGpsPoints(payload, operation, recordId);
            break;
          case 'maintenance_records':
            success = await _syncMaintenanceRecord(payload, operation, recordId);
            break;
          case 'odometer_readings':
            success = await api.confirmOdometer(
                payload['vehicle_id'].toString(), (payload['reading'] as num).toInt());
            break;
        }

        if (success) {
          // Remove from sync queue on success
          await (db.delete(db.syncQueue)..where((row) => row.id.equals(item.id))).go();
        }
      } catch (e) {
        // Log error but continue with other items
        // Item stays in queue for retry
      }
    }
  }

  Future<bool> _syncVehicle(
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    switch (operation) {
      case 'create':
      case 'update':
        final response = await api.createVehicle(payload);
        return response != null;
      case 'delete':
        // Note: API may not have delete endpoint; skip or implement if available
        return true;
      default:
        return false;
    }
  }

  Future<bool> _syncFuelRecord(
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    switch (operation) {
      case 'create':
      case 'update':
        final created = await api.createFuel({
          'vehicle': payload['vehicle_id'],
          'date': payload['filled_at']?.split('T').first ??
              DateTime.now().toIso8601String().split('T').first,
          'odometer_km': (payload['odometer'] as num?)?.round() ?? 0,
          'quantity_liters': (payload['litres'] as num?)?.toDouble() ?? 0,
          'unit_price': (payload['cost'] as num?)?.toDouble() ?? 0,
          'fuel_type': 'petrol',
          'is_full_tank': false,
        });
        return created != null;
      case 'delete':
        // Note: API may not have delete endpoint
        return true;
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
          'vehicle': payload['vehicle_id'],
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
    Map<String, dynamic> payload,
    String operation,
    String recordId,
  ) async {
    switch (operation) {
      case 'create':
      case 'update':
        final created = await api.createMaintenance({
          'vehicle': payload['vehicle_id'],
          'service_type': payload['service_type'],
          'service_date': payload['service_date'],
          'odometer_km': payload['odometer_km'],
          'cost': payload['cost'],
          'parts_replaced': payload['parts_replaced'],
          'technician': payload['technician'],
          'service_center': payload['service_center'],
          'notes': payload['notes'],
        });
        return created != null;
      case 'delete':
        // Note: API may not have delete endpoint
        return true;
      default:
        return false;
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