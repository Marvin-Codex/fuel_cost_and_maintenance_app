import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart' show AppDatabase;
import 'device_integrity.dart';
import 'api_service.dart';
import 'local_fuel_store.dart';
import 'local_gps_store.dart';
import 'local_maintenance_store.dart';
import 'local_trip_store.dart';
import 'local_vehicle_store.dart';
import 'reminder_notifications.dart';
import 'sync_service.dart';

const _taskName = 'fm.periodic-sync';
const _taskId = 'fm.periodic-sync';

/// Runs in its own isolate while the app is closed (WorkManager on Android, BGTaskScheduler on
/// iOS): uploads whatever was recorded offline, pulls the latest data and refreshes the
/// service-reminder notifications.
@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (await DeviceIntegrity.compromisedReason() != null) return true;
    final db = AppDatabase();
    try {
      final api = ApiService();
      final token = await api.getToken();
      if (token == null || token.isEmpty) return true; // signed out: nothing to do

      final vehicleStore = LocalVehicleStore(db);
      final fuelStore = LocalFuelStore(db);
      final tripStore = LocalTripStore(db);
      final gpsStore = LocalGpsStore(db);
      final maintenanceStore = LocalMaintenanceStore(db);
      await vehicleStore.load();

      await SyncService(api, db).sync(
        onAccess: (_) {},
        vehicleStore: vehicleStore,
        fuelStore: fuelStore,
        tripStore: tripStore,
        gpsStore: gpsStore,
        maintenanceStore: maintenanceStore,
      );

      final prefs = await api.getCachedPreferences();
      final enabled = prefs?['notifications_enabled'] != false;
      final reminders = await api.listMaintenanceReminders();
      await ReminderNotifications(vehicleStore).refresh(
        reminders,
        enabled: enabled,
        labelFor: (id) =>
            vehicleStore.vehicles.where((v) => v.id == id).firstOrNull?.label ?? '',
      );
      return true;
    } catch (_) {
      return false; // WorkManager retries with back-off
    } finally {
      await db.close();
    }
  });
}

/// Registers the periodic background job (Android minimum interval is 15 minutes; iOS decides
/// the real schedule). Safe to call on every launch.
Future<void> scheduleBackgroundSync() async {
  if (kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }
  try {
    await Workmanager().initialize(backgroundSyncDispatcher, isInDebugMode: false);
    await Workmanager().registerPeriodicTask(
      _taskId,
      _taskName,
      frequency: const Duration(minutes: 30),
      existingWorkPolicy: ExistingWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
      backoffPolicy: BackoffPolicy.exponential,
    );
  } catch (_) {
    // Background scheduling is best-effort; foreground sync still works.
  }
}
