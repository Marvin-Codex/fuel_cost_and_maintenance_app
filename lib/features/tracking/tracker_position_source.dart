import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'tracker_api.dart';

/// Feeds a trip with the positions reported by the vehicle's own GPS tracker instead of the
/// phone's GPS. It yields the same [Position] objects the phone would, so trip recording does not
/// care where they came from. Better data (the tracker is wired to the car, reports ignition and
/// keeps recording with the phone off), and no location permission is needed.
class TrackerPositionSource {
  TrackerPositionSource(this._api, this.vehicleId, {required this.since});

  static const pollInterval = Duration(seconds: 5);

  final TrackerApi _api;
  final String vehicleId;
  final DateTime since;

  late final StreamController<Position> _controller = StreamController<Position>(
    onListen: _start,
    onCancel: _stop,
  );
  Timer? _timer;
  DateTime? _lastSeen;
  bool _polling = false;

  Stream<Position> get stream => _controller.stream;

  void _start() {
    _poll();
    _timer = Timer.periodic(pollInterval, (_) => _poll());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _poll() async {
    if (_polling || _controller.isClosed) return;
    _polling = true;
    try {
      final points = await _api.history(vehicleId, from: _lastSeen ?? since);
      for (final p in points) {
        final seen = _lastSeen;
        if (seen != null && !p.observedAt.isAfter(seen)) continue; // already delivered
        if (p.observedAt.isBefore(since)) continue;
        _lastSeen = p.observedAt;
        if (_controller.isClosed) return;
        _controller.add(Position(
          latitude: p.point.latitude,
          longitude: p.point.longitude,
          timestamp: p.observedAt,
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: p.heading ?? 0,
          headingAccuracy: 0,
          speed: (p.speedKmh ?? 0) / 3.6, // Position.speed is m/s
          speedAccuracy: 0,
        ));
      }
    } catch (_) {
      // A missed poll (no signal) is retried on the next tick. Nothing is lost: the server
      // keeps every position, and the next call asks from the last one we saw.
    } finally {
      _polling = false;
    }
  }
}
