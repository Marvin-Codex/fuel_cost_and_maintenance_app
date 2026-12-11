import '../models/fuel_record.dart';
import '../models/gps_point.dart';
import '../models/maintenance_record.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import '../services/local_fuel_store.dart';
import '../services/local_gps_store.dart';
import '../services/local_maintenance_store.dart';
import '../services/local_trip_store.dart';
import '../services/local_vehicle_store.dart';
import 'api_service.dart';

class SyncService {
  SyncService(this.api);

  final ApiService api;

  final Set<String> _syncedFuelIds = <String>{};
  final Set<String> _syncedTripIds = <String>{};
  final Set<String> _syncedMaintenanceIds = <String>{};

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
        if (existing != null) {
          if (existing.isActive != isActive) {
            await vehicleStore.setVehicleActive(id, isActive);
          }
          continue;
        }
        final v = Vehicle(
          id: id,
          name: (row['name'] ?? '').toString(),
          type: VehicleType.car,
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
        final r = FuelRecord(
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

    // Push local fuel records not yet synced.
    try {
      final fuelRecords = fuelStore.records;
      for (final record in fuelRecords) {
        if (_syncedFuelIds.contains(record.id)) continue;
        if (record.id.startsWith('fuel-')) {
          final created = await api.createFuel({
            'vehicle': record.vehicleId,
            'date': (record.filledAt ?? DateTime.now())
                .toIso8601String()
                .split('T')
                .first,
            'odometer_km': record.odometer.round(),
            'quantity_liters': record.litres,
            'unit_price': record.costPerLitre,
            'fuel_type': 'petrol',
            'is_full_tank': false,
          });
          if (created != null) {
            _syncedFuelIds.add(record.id);
          }
        }
      }
    } catch (_) {
      // Retry on next sync.
    }

    // Pull trips.
    try {
      final rows = await api.listTrips();
      final existingTrips = tripStore.trips;
      final existingTripIds = existingTrips.map((t) => t.id).toSet();
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || existingTripIds.contains(id)) continue;
        await tripStore.upsertTrip(Trip.fromJson(id, row));
        existingTripIds.add(id);
      }
    } catch (_) {
      // Offline: keep local data.
    }

    // Push local trips not yet synced.
    try {
      final trips = tripStore.trips;
      for (final trip in trips) {
        if (_syncedTripIds.contains(trip.id)) continue;
        if (trip.id.startsWith('trip-')) {
          final created = await api.createTrip(trip.toJson());
          if (created != null) {
            _syncedTripIds.add(trip.id);
          }
        }
      }
    } catch (_) {
      // Retry on next sync.
    }

    // Sync GPS points for trips with 'trip-' prefix (local trips not yet on server).
    try {
      final localTripIds = <String, String>{}; // localId -> serverId mapping
      // First, try to match local trips with server trips via syncedTripIds
      // (This assumes trips were already synced; if not, GPS points can still be stored locally)
      final trips = tripStore.trips;
      for (final trip in trips) {
        if (!trip.id.startsWith('trip-')) continue; // Only local trips

        final points = await gpsStore.getPointsForTrip(trip.id);
        if (points.isEmpty) continue;

        // Try to upload GPS points using the local trip ID; the backend may accept it
        // or store them pending the trip's creation on the server.
        final result = await api.uploadGpsPoints(
          tripId: trip.id,
          vehicleId: trip.vehicleId,
          points: points.map((p) => p.toJson()).toList(),
        );

        if (result?['success'] == true && (result['created_count'] as int?) > 0) {
          // Points uploaded
        }
      }
    } catch (_) {
      // Retry on next sync.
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
            .upsertRecord(MaintenanceRecord.fromJson(id, row));
        existingMaintenanceIds.add(id);
      }
    } catch (_) {
      // Offline: keep local data.
    }

    // Push local maintenance records not yet synced.
    try {
      final maintenanceRecords = maintenanceStore.records;
      for (final record in maintenanceRecords) {
        if (_syncedMaintenanceIds.contains(record.id)) continue;
        if (record.id.startsWith('maintenance-')) {
          final created = await api.createMaintenance(record.toJson());
          if (created != null) {
            _syncedMaintenanceIds.add(record.id);
          }
        }
      }
    } catch (_) {
      // Retry on next sync.
    }
  }
}
