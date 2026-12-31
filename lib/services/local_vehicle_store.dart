import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../features/vehicles/odometer_tracking.dart';
import '../models/vehicle.dart' as domain;

class VehiclePreset {
  const VehiclePreset({
    required this.id,
    required this.type,
    required this.manufacturer,
    required this.model,
    required this.year,
    required this.engine,
    required this.fuelType,
    required this.tankCapacityLitres,
    required this.referenceConsumption,
    this.seatingCapacity,
    this.payloadCapacityKg,
  });

  final String id;
  final domain.VehicleType type;
  final String manufacturer;
  final String model;
  final int year;
  final String engine;
  final String fuelType;
  final double tankCapacityLitres;
  final double referenceConsumption;
  final int? seatingCapacity;
  final double? payloadCapacityKg;

  factory VehiclePreset.fromJson(Map<String, dynamic> json) {
    final category = (json['category'] ?? '').toString().toLowerCase();
    final bodyType = (json['body_type'] ?? '').toString().toLowerCase();
    final type = switch (category) {
      'bus' => domain.VehicleType.bus,
      'truck' => bodyType.contains('pickup')
          ? domain.VehicleType.pickup
          : domain.VehicleType.truck,
      'bike' ||
      'scooter' ||
      'atv' ||
      'tricycle' =>
        domain.VehicleType.motorcycle,
      'car' => bodyType.contains('suv') || bodyType.contains('crossover')
          ? domain.VehicleType.suv
          : bodyType.contains('van')
              ? domain.VehicleType.van
              : bodyType.contains('pickup')
                  ? domain.VehicleType.pickup
                  : domain.VehicleType.car,
      _ => domain.VehicleType.utility,
    };
    double? number(Object? value) =>
        value == null ? null : double.tryParse(value.toString());
    final tankCapacity = number(json['tank_capacity_liters']) ??
        number(json['tank_capacity_l']) ??
        number(json['fuel_capacity_liters']) ??
        50;
    final consumption = number(json['combined_fuel_consumption_l_100km']) ??
        number(json['city_fuel_consumption_l_100km']) ??
        number(json['highway_fuel_consumption_l_100km']) ??
        8;
    return VehiclePreset(
      id: (json['id'] ??
              'remote-${json['make']}-${json['model']}-${json['year']}')
          .toString(),
      type: type,
      manufacturer: (json['make'] ?? '').toString(),
      model: (json['model'] ?? '').toString(),
      year: int.tryParse('${json['year']}') ?? 2024,
      engine: (json['engine'] ?? json['engine_type'] ?? '').toString(),
      fuelType: (json['fuel_type'] ?? 'petrol').toString(),
      tankCapacityLitres: tankCapacity > 0 ? tankCapacity : 50,
      referenceConsumption: consumption > 0 ? consumption : 8,
      seatingCapacity: int.tryParse('${json['seats']}'),
      payloadCapacityKg: number(json['gross_weight_kg']),
    );
  }

  String get label => '$manufacturer $model ($year)';

  domain.Vehicle toVehicle(String id, {String? name}) => domain.Vehicle(
        id: id,
        name: name ?? label,
        type: type,
        manufacturer: manufacturer,
        model: model,
        year: year,
        engine: engine,
        fuelType: fuelType,
        tankCapacityLitres: tankCapacityLitres,
        referenceConsumption: referenceConsumption,
        seatingCapacity: seatingCapacity,
        payloadCapacityKg: payloadCapacityKg,
      );
}

const vehiclePresets = [
  VehiclePreset(
      id: 'toyota-corolla',
      type: domain.VehicleType.car,
      manufacturer: 'Toyota',
      model: 'Corolla',
      year: 2024,
      engine: '1.8L petrol',
      fuelType: 'Petrol',
      tankCapacityLitres: 50,
      referenceConsumption: 6.7),
  VehiclePreset(
      id: 'ford-ranger',
      type: domain.VehicleType.pickup,
      manufacturer: 'Ford',
      model: 'Ranger',
      year: 2024,
      engine: '2.0L diesel',
      fuelType: 'Diesel',
      tankCapacityLitres: 80,
      referenceConsumption: 8.5,
      payloadCapacityKg: 1100),
  VehiclePreset(
      id: 'toyota-hilux',
      type: domain.VehicleType.truck,
      manufacturer: 'Toyota',
      model: 'Hilux',
      year: 2024,
      engine: '2.8L diesel',
      fuelType: 'Diesel',
      tankCapacityLitres: 80,
      referenceConsumption: 9.5,
      payloadCapacityKg: 1000),
  VehiclePreset(
      id: 'honda-cb500',
      type: domain.VehicleType.motorcycle,
      manufacturer: 'Honda',
      model: 'CB500',
      year: 2024,
      engine: '471cc petrol',
      fuelType: 'Petrol',
      tankCapacityLitres: 17.1,
      referenceConsumption: 3.5),
  VehiclePreset(
      id: 'mercedes-sprinter',
      type: domain.VehicleType.van,
      manufacturer: 'Mercedes-Benz',
      model: 'Sprinter',
      year: 2024,
      engine: '2.0L diesel',
      fuelType: 'Diesel',
      tankCapacityLitres: 71,
      referenceConsumption: 10.2,
      payloadCapacityKg: 1400),
  VehiclePreset(
      id: 'volvo-7900',
      type: domain.VehicleType.bus,
      manufacturer: 'Volvo',
      model: '7900',
      year: 2024,
      engine: '7.7L diesel',
      fuelType: 'Diesel',
      tankCapacityLitres: 300,
      referenceConsumption: 32,
      seatingCapacity: 95),
  VehiclePreset(
      id: 'toyota-rav4',
      type: domain.VehicleType.suv,
      manufacturer: 'Toyota',
      model: 'RAV4',
      year: 2024,
      engine: '2.0L petrol',
      fuelType: 'Petrol',
      tankCapacityLitres: 55,
      referenceConsumption: 7.8),
  VehiclePreset(
      id: 'toyota-land-cruiser-utility',
      type: domain.VehicleType.utility,
      manufacturer: 'Toyota',
      model: 'Land Cruiser',
      year: 2024,
      engine: '4.2L diesel',
      fuelType: 'Diesel',
      tankCapacityLitres: 130,
      referenceConsumption: 11.5),
];

/// Drift-backed persistent store for vehicles. All operations are asynchronous
/// and survive app restarts. A fresh install starts empty.
/// Trips and GPS points point at a vehicle row, so trips in an unknown vehicle point at this hidden,
/// inactive placeholder. It is never listed, synced or counted as one of the person's vehicles.
Future<void> ensureUnknownVehicleRow(AppDatabase db) => db.customStatement(
    'INSERT OR IGNORE INTO vehicles (id, name, type, manufacturer, model, year, engine, fuel_type, '
    "tank_capacity_litres, reference_consumption, is_active) VALUES ('unknown', 'Other vehicle', 'car', "
    "'-', '-', 0, '-', 'petrol', 0, 0, 0)");

class LocalVehicleStore {
  LocalVehicleStore(this._db) {
    _initialized = _initialize();
  }

  final AppDatabase _db;
  late final Future<void> _initialized;
  final List<domain.Vehicle> _cache = [];

  Future<void> _initialize() async {
    // A new install starts with no vehicles: people add their own. Older installs were given a
    // placeholder Toyota Corolla; drop it if nothing has ever been attached to it.
    await _removeUntouchedPlaceholder();
    await _loadCache();
  }

  Future<void> _removeUntouchedPlaceholder() async {
    final row = await (_db.select(_db.vehicles)..where((v) => v.id.equals('vehicle-1')))
        .getSingleOrNull();
    if (row == null || row.manufacturer != 'Toyota' || row.model != 'Corolla') return;
    Future<int> count(String sql) async {
      try {
        final rows = await _db.customSelect(sql, variables: [Variable.withString('vehicle-1')]).get();
        return rows.first.read<int>('n');
      } catch (_) {
        return 0; // table not created yet: nothing references it
      }
    }

    final used = await count('SELECT COUNT(*) AS n FROM fuel_records WHERE vehicle_id = ?') +
        await count('SELECT COUNT(*) AS n FROM trips WHERE vehicle_id = ?') +
        await count('SELECT COUNT(*) AS n FROM gps_points WHERE vehicle_id = ?') +
        await count('SELECT COUNT(*) AS n FROM maintenance_records WHERE vehicle_id = ?') +
        await count('SELECT COUNT(*) AS n FROM sync_queue WHERE record_id = ?') +
        await count('SELECT COUNT(*) AS n FROM vehicle_plates WHERE vehicle_id = ?') +
        await count('SELECT COUNT(*) AS n FROM vehicle_odometer WHERE vehicle_id = ?');
    if (used == 0) {
      await (_db.delete(_db.vehicles)..where((v) => v.id.equals('vehicle-1'))).go();
    }
  }

  // Number plates live in their own small table (created here with raw SQL) so the generated
  // Drift schema does not have to change.
  Future<void> _ensurePlateTable() => _db.customStatement(
      'CREATE TABLE IF NOT EXISTS vehicle_plates (vehicle_id TEXT PRIMARY KEY, plate TEXT NOT NULL)');

  Future<Map<String, String>> _loadPlates() async {
    await _ensurePlateTable();
    final rows =
        await _db.customSelect('SELECT vehicle_id, plate FROM vehicle_plates').get();
    return {
      for (final r in rows) r.read<String>('vehicle_id'): r.read<String>('plate'),
    };
  }

  Future<void> _loadCache() async {
    final rows = (await _db.select(_db.vehicles).get()).where((r) => r.id != 'unknown').toList();
    final plates = await _loadPlates();
    final odo = await _loadOdometers();
    _cache
      ..clear()
      ..addAll(rows.map((r) => _vehicleFromRow(r).copyWith(
            licensePlate: plates[r.id],
            odometerKm: odo[r.id]?.km,
            odometerConfirmedKm: odo[r.id]?.confirmedKm,
          )));
  }

  // Tracked odometer per vehicle, in its own small table (raw SQL; no Drift schema change).
  Future<void> _ensureOdometerTables() async {
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS vehicle_odometer (vehicle_id TEXT PRIMARY KEY, km INTEGER NOT NULL, '
        'confirmed_km INTEGER NOT NULL, factor REAL NOT NULL DEFAULT 1.0, updated_at TEXT)');
    await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
  }

  Future<Map<String, OdometerState>> _loadOdometers() async {
    await _ensureOdometerTables();
    final rows = await _db.customSelect('SELECT * FROM vehicle_odometer').get();
    return {
      for (final r in rows)
        r.read<String>('vehicle_id'): OdometerState(
          km: r.read<int>('km'),
          confirmedKm: r.read<int>('confirmed_km'),
          factor: r.read<double>('factor'),
          updatedAt: DateTime.tryParse(r.readNullable<String>('updated_at') ?? ''),
        ),
    };
  }

  Future<void> _saveOdometer(String vehicleId, OdometerState s) async {
    await _ensureOdometerTables();
    await _db.customStatement(
      'INSERT OR REPLACE INTO vehicle_odometer (vehicle_id, km, confirmed_km, factor, updated_at) '
      'VALUES (?, ?, ?, ?, ?)',
      [vehicleId, s.km, s.confirmedKm, s.factor, s.updatedAt?.toUtc().toIso8601String()],
    );
  }

  Future<OdometerState?> odometerFor(String vehicleId) async =>
      (await _loadOdometers())[vehicleId];

  /// A real dashboard reading. Updates the tracked odometer now and, with [queue], sends it to the
  /// server when online (use false when the reading already travels inside a trip). Returns the new
  /// state, or null if the reading is below the last confirmed one.
  Future<OdometerState?> recordReading(String vehicleId, int reading,
      {bool queue = true}) async {
    await _initialized;
    final current = (await odometerFor(vehicleId)) ??
        OdometerState(
          km: _cache.where((v) => v.id == vehicleId).firstOrNull?.odometerKm ?? 0,
          confirmedKm: 0,
        );
    final next = applyReading(current, reading, DateTime.now());
    if (next == null) return null;
    await _saveOdometer(vehicleId, next);
    if (queue) {
      await _db.into(_db.syncQueue).insert(SyncQueueCompanion(
            targetTable: const Value('odometer_readings'),
            recordId: Value(vehicleId),
            operation: const Value('create'),
            payload: Value(jsonEncode({
              'vehicle_id': vehicleId,
              'reading': reading,
              'taken_at': DateTime.now().toUtc().toIso8601String(),
            })),
            createdAt: Value(DateTime.now()),
          ));
    }
    await _loadCache();
    return next;
  }

  /// A trip finished without any reading: keep the odometer moving by its distance.
  Future<void> addEstimatedDistance(String vehicleId, double distanceKm) async {
    await _initialized;
    final current = await odometerFor(vehicleId);
    if (current == null) return; // nothing known to build on yet
    await _saveOdometer(vehicleId, withEstimatedDistance(current, distanceKm, DateTime.now()));
    await _loadCache();
  }

  /// The server's figures win, unless this phone still has trips or readings waiting to be sent
  /// (the server has not seen them yet, so its number is behind ours).
  Future<void> applyServerOdometer(
      String vehicleId, int km, int confirmedKm, double? factor) async {
    await _initialized;
    final pending = await (_db.select(_db.syncQueue)
          ..where((r) => r.targetTable.isIn(['odometer_readings', 'trips'])))
        .get();
    if (pending.isNotEmpty) return;
    final local = await odometerFor(vehicleId);
    await _saveOdometer(
        vehicleId,
        OdometerState(
          km: km,
          confirmedKm: confirmedKm,
          factor: factor ?? local?.factor ?? 1.0,
          updatedAt: DateTime.now(),
        ));
    await _loadCache();
  }

  /// Small key/value settings kept on this phone.
  Future<String?> setting(String key) async {
    await _ensureOdometerTables();
    final rows = await _db
        .customSelect('SELECT value FROM app_settings WHERE key = ?',
            variables: [Variable.withString(key)])
        .get();
    return rows.isEmpty ? null : rows.first.read<String>('value');
  }

  Future<void> putSetting(String key, String value) async {
    await _ensureOdometerTables();
    await _db.customStatement(
        'INSERT OR REPLACE INTO app_settings (key, value) VALUES (?, ?)', [key, value]);
  }

  /// Whether to offer the optional odometer check around trips (default: yes).
  Future<bool> get askForOdometer async {
    await _ensureOdometerTables();
    final rows = await _db
        .customSelect("SELECT value FROM app_settings WHERE key = 'ask_odometer'")
        .get();
    return rows.isEmpty || rows.first.read<String>('value') != 'off';
  }

  Future<void> setAskForOdometer(bool on) async {
    await _ensureOdometerTables();
    await _db.customStatement(
        "INSERT OR REPLACE INTO app_settings (key, value) VALUES ('ask_odometer', ?)",
        [on ? 'on' : 'off']);
  }

  /// Normalised the way the server stores plates: trimmed, upper case, at most 20 characters.
  static String? normalizePlate(String? raw) {
    final v = (raw ?? '').replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim().toUpperCase();
    if (v.isEmpty) return null;
    return v.length > 20 ? v.substring(0, 20) : v;
  }

  /// Saves (or, with null/empty, clears) a vehicle's number plate.
  /// True while an edit to this vehicle is still waiting to be sent to the server.
  Future<bool> hasPendingSync(String vehicleId) async {
    await _initialized;
    final rows = await (_db.select(_db.syncQueue)
          ..where((r) => r.targetTable.equals('vehicles') & r.recordId.equals(vehicleId))
          ..limit(1))
        .get();
    return rows.isNotEmpty;
  }

  /// Applies what the server (e.g. an edit made on the web) says about a vehicle. Not queued.
  Future<void> applyServerDetails(
    String id, {
    required String name,
    required String manufacturer,
    required String model,
    int? year,
    String? fuelType,
    double? tankCapacityLitres,
    int? seatingCapacity,
    String? type,
  }) async {
    await _initialized;
    await (_db.update(_db.vehicles)..where((r) => r.id.equals(id))).write(
      VehiclesCompanion(
        name: name.isEmpty ? const Value.absent() : Value(name),
        manufacturer: Value(manufacturer),
        model: Value(model),
        year: year == null ? const Value.absent() : Value(year),
        fuelType: (fuelType == null || fuelType.isEmpty) ? const Value.absent() : Value(fuelType),
        tankCapacityLitres:
            tankCapacityLitres == null ? const Value.absent() : Value(tankCapacityLitres),
        seatingCapacity: seatingCapacity == null ? const Value.absent() : Value(seatingCapacity),
        type: (type == null || type.isEmpty) ? const Value.absent() : Value(type),
      ),
    );
    await _loadCache();
  }

  Future<void> setPlate(String vehicleId, String? plate) async {
    await _initialized;
    await _ensurePlateTable();
    final value = normalizePlate(plate);
    if (value == null) {
      await _db.customStatement('DELETE FROM vehicle_plates WHERE vehicle_id = ?', [vehicleId]);
    } else {
      await _db.customStatement(
          'INSERT OR REPLACE INTO vehicle_plates (vehicle_id, plate) VALUES (?, ?)',
          [vehicleId, value]);
    }
    await _loadCache();
  }

  /// Loads vehicles from the database into the synchronous cache. Call once
  /// after construction (e.g. in `State.initState`) before reading `vehicles`.
  Future<void> load() async {
    await _initialized;
    await _loadCache();
  }

  domain.Vehicle _vehicleFromRow(Vehicle row) => domain.Vehicle(
        id: row.id,
        name: row.name,
        type: _parseVehicleType(row.type),
        manufacturer: row.manufacturer,
        model: row.model,
        year: row.year,
        engine: row.engine,
        fuelType: row.fuelType,
        tankCapacityLitres: row.tankCapacityLitres,
        referenceConsumption: row.referenceConsumption,
        seatingCapacity: row.seatingCapacity,
        payloadCapacityKg: row.payloadCapacityKg,
        isActive: row.isActive,
      );

  domain.VehicleType _parseVehicleType(String value) {
    try {
      return domain.VehicleType.values.firstWhere((e) => e.name == value);
    } catch (_) {
      return domain.VehicleType.car;
    }
  }

  VehiclesCompanion _vehicleCompanion(domain.Vehicle vehicle) =>
      VehiclesCompanion(
        id: Value(vehicle.id),
        name: Value(vehicle.name),
        type: Value(vehicle.type.name),
        manufacturer: Value(vehicle.manufacturer),
        model: Value(vehicle.model),
        year: Value(vehicle.year),
        engine: Value(vehicle.engine),
        fuelType: Value(vehicle.fuelType),
        tankCapacityLitres: Value(vehicle.tankCapacityLitres),
        referenceConsumption: Value(vehicle.referenceConsumption),
        seatingCapacity: Value(vehicle.seatingCapacity),
        payloadCapacityKg: Value(vehicle.payloadCapacityKg),
        isActive: Value(vehicle.isActive),
      );

  /// Returns all vehicles (synchronous cache). Call `load()` first.
  List<domain.Vehicle> get vehicles => List.unmodifiable(_cache);

  /// Returns all vehicles from the database (async, always fresh).
  Future<List<domain.Vehicle>> get vehiclesAsync async {
    await _initialized;
    final rows = (await _db.select(_db.vehicles).get()).where((r) => r.id != 'unknown');
    return rows.map(_vehicleFromRow).toList();
  }

  /// Inserts or replaces a vehicle by id.
  /// Old local id -> server id, for vehicles the server has since given an id of its own.
  /// The screens use it to keep the selected vehicle selected.
  final Map<String, String> rekeyed = {};

  /// Swaps a vehicle's phone-made id for the id the server gave it, everywhere it is used:
  /// the vehicle, its fuel, trips, GPS, maintenance, plate, odometer and any queued uploads.
  Future<void> rekeyVehicle(String oldId, String newId) async {
    await _initialized;
    if (oldId == newId) return;
    await _ensurePlateTable();
    await _db.transaction(() async {
      final row = await (_db.select(_db.vehicles)..where((v) => v.id.equals(oldId)))
          .getSingleOrNull();
      if (row == null) return;
      final clash = await (_db.select(_db.vehicles)..where((v) => v.id.equals(newId)))
          .getSingleOrNull();
      if (clash == null) {
        await _db.into(_db.vehicles).insert(row.copyWith(id: newId), mode: InsertMode.replace);
      }
      for (final table in ['fuel_records', 'trips', 'gps_points', 'maintenance_records']) {
        await _db.customStatement(
            'UPDATE $table SET vehicle_id = ? WHERE vehicle_id = ?', [newId, oldId]);
      }
      for (final table in ['vehicle_plates', 'vehicle_odometer', 'odometer_trip_draft']) {
        try {
          await _db.customStatement(
              'UPDATE OR REPLACE $table SET vehicle_id = ? WHERE vehicle_id = ?',
              [newId, oldId]);
        } catch (_) {} // table not created yet
      }
      await _db.customStatement(
          'UPDATE sync_queue SET record_id = ? WHERE record_id = ?', [newId, oldId]);
      await _db.customStatement('UPDATE sync_queue SET payload = REPLACE(payload, ?, ?)',
          ['"vehicle_id":"$oldId"', '"vehicle_id":"$newId"']);
      await _db.customStatement('UPDATE sync_queue SET payload = REPLACE(payload, ?, ?)',
          ['"id":"$oldId"', '"id":"$newId"']);
      await (_db.delete(_db.vehicles)..where((v) => v.id.equals(oldId))).go();
    });
    rekeyed[oldId] = newId;
    await _loadCache();
  }

  Future<void> upsertVehicle(domain.Vehicle vehicle, {bool queue = true}) async {
    await _initialized;
    await _ensurePlateTable();
    await _db.transaction(() async {
      await _db.into(_db.vehicles).insert(
            _vehicleCompanion(vehicle),
            mode: InsertMode.replace,
          );
      final plate = normalizePlate(vehicle.licensePlate);
      if (plate != null) {
        await _db.customStatement(
            'INSERT OR REPLACE INTO vehicle_plates (vehicle_id, plate) VALUES (?, ?)',
            [vehicle.id, plate]);
      }
      // Add to sync queue if this is a local record (not from server)
      if (queue && !vehicle.id.startsWith('server-')) {
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('vehicles'),
                recordId: Value(vehicle.id),
                operation: const Value('update'),
                payload: Value(jsonEncode({
                  'id': vehicle.id,
                  'name': vehicle.name,
                  'type': vehicle.type.name,
                  'manufacturer': vehicle.manufacturer,
                  'model': vehicle.model,
                  'year': vehicle.year,
                  'engine': vehicle.engine,
                  'fuel_type': vehicle.fuelType,
                  'tank_capacity_litres': vehicle.tankCapacityLitres,
                  'reference_consumption': vehicle.referenceConsumption,
                  'seating_capacity': vehicle.seatingCapacity,
                  'payload_capacity_kg': vehicle.payloadCapacityKg,
                  'license_plate': normalizePlate(vehicle.licensePlate),
                  'is_active': vehicle.isActive,
                })),
                createdAt: Value(DateTime.now()),
              ),
            );
      }
    });
    await _loadCache();
  }

  Future<void> setVehicleActive(String id, bool isActive, {bool queue = true}) async {
    await _initialized;
    await _db.transaction(() async {
      await (_db.update(_db.vehicles)..where((row) => row.id.equals(id))).write(
        VehiclesCompanion(isActive: Value(isActive)),
      );
      // Add to sync queue if this is a local record
      if (queue && !id.startsWith('server-')) {
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('vehicles'),
                recordId: Value(id),
                operation: const Value('update'),
                payload: Value(jsonEncode({
                  'id': id,
                  'is_active': isActive,
                })),
                createdAt: Value(DateTime.now()),
              ),
            );
      }
    });
    await _loadCache();
  }

  Future<void> permanentlyDeleteVehicle(String id) async {
    await _initialized;
    await _db.transaction(() async {
      await (_db.delete(_db.fuelRecords)
            ..where((row) => row.vehicleId.equals(id)))
          .go();
      await (_db.delete(_db.trips)..where((row) => row.vehicleId.equals(id)))
          .go();
      await (_db.delete(_db.maintenanceRecords)
            ..where((row) => row.vehicleId.equals(id)))
          .go();
      await (_db.delete(_db.vehicles)..where((row) => row.id.equals(id))).go();
      await _ensurePlateTable();
      await _db.customStatement('DELETE FROM vehicle_plates WHERE vehicle_id = ?', [id]);
      // Add to sync queue for deleted records (if local)
      if (!id.startsWith('server-')) {
        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion(
                targetTable: const Value('vehicles'),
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

  /// Adds a new vehicle from a preset, generating a unique id.
  Future<void> addVehicle({required VehiclePreset preset}) async {
    await _initialized;
    final all = _cache;
    await upsertVehicle(preset.toVehicle('vehicle-${all.length + 1}'));
  }
}
