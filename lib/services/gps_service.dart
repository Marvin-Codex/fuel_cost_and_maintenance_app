import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/gps_point.dart';

/// Sampling configuration for trip capture: a point is kept when EITHER the
/// time OR the distance threshold is reached — whichever comes first.
class GpsFilterConfig {
  const GpsFilterConfig({
    required this.timeIntervalSeconds,
    required this.distanceIntervalMeters,
  });

  /// Minimum seconds between kept points.
  final int timeIntervalSeconds;

  /// Minimum metres between kept points.
  final int distanceIntervalMeters;
}

/// Default filter — 5 s or 10 m, whichever first (README §3 step 6).
const GpsFilterConfig defaultGpsFilter = GpsFilterConfig(
  timeIntervalSeconds: 5,
  distanceIntervalMeters: 10,
);

/// Single home for location permission handling and battery-conscious
/// sampling. Screens must not call `Geolocator` directly — subscribe to
/// [pointsStream] after [startTrip] instead.
class GpsService {
  GpsService();

  final _pointsController = StreamController<GpsPoint>.broadcast();
  StreamSubscription<Position>? _subscription;
  GpsFilterConfig _filter = defaultGpsFilter;
  int? _currentOdometer;
  DateTime _lastPointTime = DateTime.fromMillisecondsSinceEpoch(0);
  LatLng? _lastPoint;
  bool _closed = false;

  /// Filtered GPS points for the active trip. Broadcast — multiple listeners
  /// (e.g. a live map and a stats widget) can subscribe independently.
  Stream<GpsPoint> get pointsStream => _pointsController.stream;

  /// Whether a position stream is currently running.
  bool get isTracking => _subscription != null;

  /// Validates location services and permissions, then starts the foreground
  /// position stream. Throws [Exception] with a user-presentable message when
  /// tracking is impossible.
  Future<void> startTrip({int? odometer, GpsFilterConfig? filter}) async {
    _filter = filter ?? defaultGpsFilter;
    _currentOdometer = odometer;
    _lastPointTime = DateTime.fromMillisecondsSinceEpoch(0);
    _lastPoint = null;

    bool serviceEnabled;
    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      throw Exception('Location services are unavailable on this device.');
    }
    if (!serviceEnabled) {
      throw Exception('Turn on location services to record a trip.');
    }

    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
    } catch (_) {
      permission = LocationPermission.denied;
    }
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
          'Location permission is required to record a trip. Grant it in device settings.');
    }

    // distanceFilter does the coarse battery-friendly work on the platform
    // side; the finer "whichever first" filter runs in [_handlePosition].
    await _subscription?.cancel();
    _subscription = Geolocator.getPositionStream(
      locationSettings: tripSettings(distanceFilterMeters: _filter.distanceIntervalMeters),
    ).listen(
      _handlePosition,
      onError: (Object error) => _pointsController.addError(error),
      cancelOnError: false,
    );
  }

  /// Location settings for recording a trip, shared by every screen that records one.
  /// High accuracy (real GPS, not cell/Wi-Fi guesses) so the trail follows the road, and the
  /// stream keeps running when the app is minimised or the screen is off: Android runs it in a
  /// foreground service (ongoing notification + wake lock); iOS gets background updates.
  static LocationSettings tripSettings({int distanceFilterMeters = 10}) {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilterMeters,
          intervalDuration: const Duration(seconds: 3),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Recording your trip',
            notificationText:
                'Fuel & Maintenance is tracking this trip in the background.',
            notificationChannelName: 'Trip recording',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return AppleSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilterMeters,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
          allowBackgroundLocationUpdates: true,
        );
      default:
        return LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: distanceFilterMeters);
    }
  }

  /// Odometer reading stamped onto all subsequently captured points.
  void setOdometer(int value) => _currentOdometer = value;

  /// Stops the position stream and forgets the per-trip filter state.
  Future<void> stopTrip() async {
    await _subscription?.cancel();
    _subscription = null;
    _lastPointTime = DateTime.fromMillisecondsSinceEpoch(0);
    _lastPoint = null;
  }

  void _handlePosition(Position position) {
    if (_closed || _pointsController.isClosed) return;
    final capturedAt = position.timestamp.toLocal();
    final point = LatLng(position.latitude, position.longitude);

    final secondsSinceLast =
        capturedAt.difference(_lastPointTime).inMilliseconds / 1000.0;
    final metresSinceLast = _lastPoint == null
        ? double.infinity
        : Geolocator.distanceBetween(
            _lastPoint!.latitude,
            _lastPoint!.longitude,
            point.latitude,
            point.longitude,
          );

    final shouldKeep = secondsSinceLast >= _filter.timeIntervalSeconds ||
        metresSinceLast >= _filter.distanceIntervalMeters;
    if (!shouldKeep) return;

    _lastPointTime = capturedAt;
    _lastPoint = point;
    _pointsController.add(GpsPoint(
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      speedKmh: position.speed.isFinite && position.speed >= 0
          ? position.speed * 3.6
          : null,
      heading: position.heading,
      odometer: _currentOdometer,
      timestamp: capturedAt,
    ));
  }

  Future<void> dispose() async {
    _closed = true;
    await _subscription?.cancel();
    _subscription = null;
    await _pointsController.close();
  }
}
