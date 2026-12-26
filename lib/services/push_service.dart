import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_service.dart';

/// Runs when a push arrives while the app is closed. The system shows the notification itself;
/// this only has to exist (and start Firebase) so the message is delivered.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Push notifications from the server (service reminders and alerts), so they reach people whose
/// app is closed. Everything here is optional: with Firebase unavailable the app carries on and
/// the local reminder notifications still work.
class PushService {
  static bool _ready = false;
  static final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();

  String? _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;

  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  /// Call once from `main()`.
  static Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      await _local.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Registers this phone with the server for the signed-in account. Safe to call repeatedly.
  Future<void> register(ApiService api) async {
    if (!_ready) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token == null) return;
      _token = token;
      await api.registerDevice(token, Platform.isIOS ? 'ios' : 'android');
      _refreshSub ??= messaging.onTokenRefresh.listen((fresh) {
        _token = fresh;
        unawaited(api.registerDevice(fresh, Platform.isIOS ? 'ios' : 'android').then((_) {}, onError: (_) {}));
      });
      // The system only shows pushes by itself while the app is closed or in the background.
      _foregroundSub ??= FirebaseMessaging.onMessage.listen(_showInForeground);
    } catch (_) {
      // Offline or Firebase unavailable: try again next start.
    }
  }

  /// Stops pushes to this phone for the account that is signing out.
  Future<void> unregister(ApiService api) async {
    final token = _token;
    if (!_ready || token == null) return;
    try {
      await api.unregisterDevice(token);
    } catch (_) {
      // The server also drops tokens Firebase reports as dead.
    }
    _token = null;
  }

  Future<void> _showInForeground(RemoteMessage message) async {
    final note = message.notification;
    if (note == null) return;
    await _local.show(
      message.hashCode,
      note.title,
      note.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'service_reminders',
          'Service reminders',
          channelDescription: 'Oil changes and other services that are due',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  void dispose() {
    _refreshSub?.cancel();
    _foregroundSub?.cancel();
  }
}
