import 'package:latlong2/latlong.dart';

/// Latest reported fix of a tracker.
class TrackerFix {
  const TrackerFix({
    required this.point,
    required this.observedAt,
    this.speedKmh,
    this.heading,
    this.ignition,
    this.batteryV,
  });

  final LatLng point;
  final DateTime observedAt;
  final double? speedKmh;
  final double? heading;
  final bool? ignition;
  final double? batteryV;

  static TrackerFix? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final lat = (json['latitude'] as num?)?.toDouble();
    final lng = (json['longitude'] as num?)?.toDouble();
    final at = DateTime.tryParse('${json['observed_at']}');
    if (lat == null || lng == null || at == null) return null;
    return TrackerFix(
      point: LatLng(lat, lng),
      observedAt: at.toLocal(),
      speedKmh: (json['speed_kmh'] as num?)?.toDouble(),
      heading: (json['heading'] as num?)?.toDouble(),
      ignition: json['ignition'] as bool?,
      batteryV: (json['battery_v'] as num?)?.toDouble(),
    );
  }
}

enum TrackerState { moving, idle, offline }

class Tracker {
  const Tracker({
    required this.id,
    required this.name,
    required this.identifier,
    required this.state,
    this.vehicleId,
    this.vehicleName,
    this.vehiclePlate,
    this.last,
  });

  final String id;
  final String name;
  final String identifier;
  final String? vehicleId;
  final String? vehicleName;
  final String? vehiclePlate;
  final TrackerState state;
  final TrackerFix? last;

  String get title {
    final base = (vehicleName != null && vehicleName!.isNotEmpty) ? vehicleName! : name;
    final plate = vehiclePlate;
    return plate == null || plate.isEmpty ? base : '$base · $plate';
  }

  static Tracker fromJson(Map<String, dynamic> json) => Tracker(
        id: '${json['id']}',
        name: '${json['name'] ?? ''}',
        identifier: '${json['identifier'] ?? ''}',
        vehicleId: json['vehicle'] == null ? null : '${json['vehicle']}',
        vehicleName: json['vehicle_name'] as String?,
        vehiclePlate: json['vehicle_plate'] as String?,
        state: switch (json['state']) {
          'moving' => TrackerState.moving,
          'idle' => TrackerState.idle,
          _ => TrackerState.offline,
        },
        last: TrackerFix.tryParse(json['last']),
      );
}

/// One recorded position of a vehicle, from the history endpoint.
class TrackPoint {
  const TrackPoint({required this.point, required this.observedAt, this.speedKmh, this.heading});

  final LatLng point;
  final DateTime observedAt;
  final double? speedKmh;
  final double? heading;

  static TrackPoint? tryParse(Object? json) {
    final fix = TrackerFix.tryParse(json);
    if (fix == null) return null;
    return TrackPoint(
        point: fix.point, observedAt: fix.observedAt, speedKmh: fix.speedKmh, heading: fix.heading);
  }
}
