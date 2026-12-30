import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';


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
  static const _pendingResetKey = 'push.pending_token_reset';
  static const _store = FlutterSecureStorage();
  static bool _ready = false;

  /// Called whenever a push arrives while the app is open, so the inbox can refresh at once.
  static void Function()? onForeground;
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
      await _finishPendingReset();
    } catch (_) {
      _ready = false;
    }
  }

  /// A sign-out that could not reach the server leaves this phone's token on the old account.
  /// Deleting the token at Firebase makes the server's next send to it fail, and it then drops
  /// the token, so the previous account stops getting pushes here. Retried until it works.
  static Future<void> _finishPendingReset() async {
    try {
      if (await _store.read(key: _pendingResetKey) != '1') return;
      await FirebaseMessaging.instance.deleteToken();
      await _store.delete(key: _pendingResetKey);
    } catch (_) {
      // Still offline: the flag stays and this runs again on the next start.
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

  /// Stops pushes to this phone for the account that is signing out. If the server cannot be
  /// reached, the token is invalidated at Firebase instead (now, or on the next start).
  Future<void> unregister(ApiService api) async {
    if (!_ready) return;
    final token = _token;
    var removed = false;
    if (token != null) {
      try {
        await api.unregisterDevice(token);
        removed = true;
      } catch (_) {
        // Offline: handled below.
      }
    }
    _token = null;
    if (removed) return;
    try {
      await _store.write(key: _pendingResetKey, value: '1');
    } catch (_) {}
    await _finishPendingReset();
  }

  Future<void> _showInForeground(RemoteMessage message) async {
    onForeground?.call();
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
