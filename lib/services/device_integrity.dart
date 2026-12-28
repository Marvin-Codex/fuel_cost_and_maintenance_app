import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Detects rooted / jailbroken phones. The app refuses to run on them. Only enforced in release
/// builds, so emulators and developer phones keep working.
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
}
