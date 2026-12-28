import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../features/map/danger_zones.dart';
import '../features/map/map_api.dart';
import '../features/map/map_cache.dart';
import 'api_service.dart';
import 'danger_alerts.dart';

/// Optional always-on watch: while switched on, the phone keeps a low-power location stream
/// (Android foreground service / iOS background location) and sends a notification when it
/// enters a reported danger zone, even if no trip is being recorded. Off by default because
/// it uses battery; started from Settings or when the app opens with it enabled.
class DangerWatch {
  DangerWatch._();
  static final DangerWatch instance = DangerWatch._();
  static const storageKey = 'danger_watch';

  StreamSubscription<Position>? _sub;
  DangerZones _zones = DangerZones.empty;
  LatLng? _zonesAt;
  DateTime _zonesAtTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _loading = false;
  final Map<String, DateTime> _alerted = {};

  bool get running => _sub != null;

  /// Starts watching. Returns false when location permission is refused.
  Future<bool> start(ApiService api, {MapCache? cache}) async {
    if (running) return true;
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    final map = MapApi(api, cache: cache);
    _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
      (p) => _onPosition(map, LatLng(p.latitude, p.longitude)),
      onError: (_) {},
    );
    return true;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _zones = DangerZones.empty;
    _zonesAt = null;
  }

  static LocationSettings _settings() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 100,
          intervalDuration: const Duration(seconds: 20),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Danger zone alerts are on',
            notificationText: 'Watching for reported unsafe areas near you.',
            notificationChannelName: 'Danger zone watch',
            setOngoing: true,
          ),
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return AppleSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 100,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: true,
          showBackgroundLocationIndicator: true,
          allowBackgroundLocationUpdates: true,
        );
      default:
        return const LocationSettings(
            accuracy: LocationAccuracy.medium, distanceFilter: 100);
    }
  }

  void _onPosition(MapApi map, LatLng here) {
    final stale = DateTime.now().difference(_zonesAtTime).inMinutes >= 10 ||
        (_zonesAt != null &&
            const Distance().as(LengthUnit.Meter, _zonesAt!, here) > 4000);
    if (stale && !_loading) {
      _loading = true;
      DangerZones.load(map, [here], radiusM: 8000).then((z) {
        _zones = z;
        _zonesAt = here;
        _zonesAtTime = DateTime.now();
        _loading = false;
        _alertFor(here);
      });
    }
    _alertFor(here);
  }

  /// One alert per zone every six hours, so sitting at home inside a zone is not a nag.
  void _alertFor(LatLng here) {
    final now = DateTime.now();
    for (final z in _zones.containing(here)) {
      final last = _alerted[z.id];
      if (last != null && now.difference(last).inHours < 6) continue;
      _alerted[z.id] = now;
      unawaited(DangerAlerts.notify('Danger zone nearby',
          'Reported ${z.info.label.toLowerCase()} in this area. Stay alert.'));
    }
  }
}
