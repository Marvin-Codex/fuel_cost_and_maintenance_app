import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api_service.dart';

/// Detects rooted / jailbroken phones. The app refuses to run on them and reports the device
/// to the server so staff can review it. Only enforced in release builds, so emulators and
/// developer phones keep working.
class DeviceIntegrity {
  static const _channel = MethodChannel('fuelapp/integrity');

  /// A human-readable reason when the phone looks rooted, else null. If the check can't run,
  /// the app is allowed to start (fail open) rather than locking everyone out.
  static Future<String?> compromisedReason() async {
    if (!kReleaseMode) return null;
    try {
      return await _channel.invokeMethod<String>('rootReason');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Tells the server this install is on a compromised phone. Best effort; retried next launch.
  static Future<void> report(ApiService api, String reason) async {
    try {
      final id = await api.installId();
      await api.request('POST', '/api/v1/auth/integrity/report/', body: {
        'install_id': id,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'reason': reason,
      });
    } catch (_) {}
  }
}
