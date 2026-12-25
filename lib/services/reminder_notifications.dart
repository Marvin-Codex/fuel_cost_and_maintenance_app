import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../features/reminders/reminder_rules.dart';
import 'local_vehicle_store.dart';

/// Phone notifications for service reminders. Date-based reminders are scheduled with the system,
/// so they arrive even when the app is closed; distance-based ones (due soon / overdue) are shown
/// whenever the app refreshes its reminders. Each reminder alerts once per status.
class ReminderNotifications {
  ReminderNotifications(this._settings);

  final LocalVehicleStore _settings;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'service_reminders',
      'Service reminders',
      channelDescription: 'Oil changes and other services that are due',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  bool get _supported => Platform.isAndroid || Platform.isIOS;

  Future<bool> _init() async {
    if (!_supported) return false;
    if (_ready) return true;
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ));
      _ready = true;
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Asks the system once; later calls do nothing so the user is never nagged.
  Future<void> _askPermissionOnce() async {
    if ((await _settings.setting('notif_permission_asked')) == 'yes') return;
    await _settings.putSetting('notif_permission_asked', 'yes');
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<List<int>> _storedScheduled() async =>
      ((await _settings.setting('scheduled_reminders')) ?? '')
          .split(',')
          .map(int.tryParse)
          .whereType<int>()
          .toList();

  /// Brings the phone's notifications in line with [reminders] (the server's current list).
  /// With [enabled] false, everything scheduled is cancelled.
  Future<void> refresh(
    List<Map<String, dynamic>> reminders, {
    required bool enabled,
    String Function(String? vehicleId)? labelFor,
    DateTime? now,
  }) async {
    try {
      if (!await _init()) return;
      for (final id in await _storedScheduled()) {
        await _plugin.cancel(id);
      }
      await _settings.putSetting('scheduled_reminders', '');
      if (!enabled) return;

      final open = reminders.where(isOpenReminder).toList();
      if (open.isNotEmpty) await _askPermissionOnce();

      // Distance- or date-based reminders that are already due: once per status.
      final notified = ((await _settings.setting('notified_reminders')) ?? '')
          .split(',')
          .where((k) => k.isNotEmpty)
          .toList();
      for (final alert in dueAlerts(open, labelFor: labelFor)) {
        if (notified.contains(alert.key)) continue;
        await _plugin.show(alert.id, alert.title, alert.body, _details);
        notified.add(alert.key);
      }
      final kept = notified.length > 200 ? notified.sublist(notified.length - 200) : notified;
      await _settings.putSetting('notified_reminders', kept.join(','));

      // Date-based ones: scheduled with the system so they fire with the app closed.
      final scheduled = <int>[];
      for (final alert in scheduledAlerts(open, now ?? DateTime.now(), labelFor: labelFor)) {
        await _plugin.zonedSchedule(
          alert.id,
          alert.title,
          alert.body,
          tz.TZDateTime.from(alert.at.toUtc(), tz.UTC),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        scheduled.add(alert.id);
      }
      await _settings.putSetting('scheduled_reminders', scheduled.join(','));
    } catch (_) {
      // Notifications are a convenience: never let them break syncing.
    }
  }
}
