import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// A system notification (heads-up, with sound) for entering a reported danger zone, so the
/// warning reaches the driver even when the app is minimised or the screen is off while a
/// trip is being recorded. Best effort: any failure is ignored.
class DangerAlerts {
  DangerAlerts._();
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> notify(String title, String body, {int id = 7100}) async {
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    try {
      if (!_ready) {
        await _plugin.initialize(const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false),
        ));
        _ready = true;
      }
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'danger_zones',
            'Danger zone alerts',
            channelDescription: 'Warnings when you enter a reported unsafe area',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(presentSound: true),
        ),
      );
    } catch (_) {}
  }
}
