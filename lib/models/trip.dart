/// Stands in for "no stored vehicle": the trip was made in a vehicle that is not in the app.
/// Nothing about it is ever attached to a real vehicle.
const unknownVehicleId = 'unknown';

class Trip {
  const Trip({
    required this.id,
    required this.vehicleId,
    required this.startLocation,
    required this.destination,
    required this.startedAt,
    required this.endedAt,
    required this.distanceKm,
    this.startOdometerKm,
    this.endOdometerKm,
    this.fuelConsumedLiters,
    this.fuelPricePerLiter,
    this.notes = '',
    this.clientId,
    this.estFuelUsedLiters,
    this.estFuelCost,
    this.estTankStartLiters,
    this.estTankEndLiters,
    this.estBasis,
  });

  final String id;
  final String vehicleId;
  final String startLocation;
  final String destination;
  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceKm;
  final int? startOdometerKm;
  final int? endOdometerKm;
  final double? fuelConsumedLiters;
  final double? fuelPricePerLiter;
  final String notes;
  final String? clientId;

  /// The system's own fuel estimates for this trip, kept apart from anything measured.
  final double? estFuelUsedLiters;
  final double? estFuelCost;
  final double? estTankStartLiters;
  final double? estTankEndLiters;
  final String? estBasis;

  double get fuelCost =>
      (fuelConsumedLiters ?? 0) * (fuelPricePerLiter ?? 0);

  int get durationSeconds => endedAt.difference(startedAt).inSeconds;

  double? get averageSpeedKmh {
    final hours = durationSeconds / 3600.0;
    if (hours <= 0) return null;
    return distanceKm / hours;
  }

  Map<String, dynamic> toJson() => {
        if (vehicleId != unknownVehicleId) 'vehicle': vehicleId,
        'start_location': startLocation,
        'destination': destination,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt.toUtc().toIso8601String(),
        'distance_km': distanceKm,
        'start_odometer_km': startOdometerKm,
        'end_odometer_km': endOdometerKm,
        'fuel_consumed_liters': fuelConsumedLiters,
        'fuel_price_per_liter': fuelPricePerLiter,
        'notes': notes,
        'client_id': clientId,
      };

  factory Trip.fromJson(String id, Map<String, dynamic> json) {
    DateTime parseDate(dynamic v) {
      if (v is DateTime) return v;
      return DateTime.tryParse('$v')?.toLocal() ?? DateTime.now();
    }

    return Trip(
      id: id,
      vehicleId: (json['vehicle'] ?? json['vehicle_id'] ?? unknownVehicleId).toString(),
      startLocation: (json['start_location'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      startedAt: parseDate(json['started_at']),
      endedAt: parseDate(json['ended_at']),
      distanceKm: double.tryParse('${json['distance_km']}') ?? 0,
      startOdometerKm: int.tryParse('${json['start_odometer_km']}'),
      endOdometerKm: int.tryParse('${json['end_odometer_km']}'),
      fuelConsumedLiters: double.tryParse('${json['fuel_consumed_liters']}'),
      fuelPricePerLiter: double.tryParse('${json['fuel_price_per_liter']}'),
      notes: (json['notes'] ?? '').toString(),
      clientId: json['client_id']?.toString(),
      estFuelUsedLiters: double.tryParse('${json['est_fuel_used_liters']}'),
      estFuelCost: double.tryParse('${json['est_fuel_cost']}'),
      estTankStartLiters: double.tryParse('${json['est_tank_start_liters']}'),
      estTankEndLiters: double.tryParse('${json['est_tank_end_liters']}'),
      estBasis: json['est_basis']?.toString(),
    );
  }
}
