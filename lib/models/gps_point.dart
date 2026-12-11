/// A GPS point captured during a trip.
///
/// Mirrors the serialized shape of the backend's `GpsPoint` model
/// (`backend/trips/models.py`) and the `gps_points` Drift table.
class GpsPoint {
  const GpsPoint({
    this.id = '',
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.speedKmh,
    this.heading,
    this.odometer,
    this.speedAccuracyKmh,
    this.horizontalAccuracy,
    required this.timestamp,
  });

  /// Local database identity. Empty until the point has been persisted.
  final String id;
  final double latitude;
  final double longitude;
  final double? altitude;

  /// Ground speed in km/h, or null when the fix had no speed.
  final double? speedKmh;

  /// Direction of travel in degrees (0 = north, clockwise).
  final double? heading;
  final int? odometer;
  final double? speedAccuracyKmh;
  final double? horizontalAccuracy;
  final DateTime timestamp;

  GpsPoint copyWith({
    String? id,
    double? latitude,
    double? longitude,
    double? altitude,
    double? speedKmh,
    double? heading,
    int? odometer,
    double? speedAccuracyKmh,
    double? horizontalAccuracy,
    DateTime? timestamp,
  }) =>
      GpsPoint(
        id: id ?? this.id,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        altitude: altitude ?? this.altitude,
        speedKmh: speedKmh ?? this.speedKmh,
        heading: heading ?? this.heading,
        odometer: odometer ?? this.odometer,
        speedAccuracyKmh: speedAccuracyKmh ?? this.speedAccuracyKmh,
        horizontalAccuracy: horizontalAccuracy ?? this.horizontalAccuracy,
        timestamp: timestamp ?? this.timestamp,
      );

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        if (altitude != null) 'altitude': altitude,
        if (speedKmh != null) 'speed_kmh': speedKmh,
        if (heading != null) 'heading': heading,
        if (odometer != null) 'odometer': odometer,
        if (speedAccuracyKmh != null) 'speed_accuracy_kmh': speedAccuracyKmh,
        if (horizontalAccuracy != null)
          'horizontal_accuracy': horizontalAccuracy,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };
}
