import '../services/units.dart';
enum VehicleType { car, truck, motorcycle, bus, van, suv, pickup, utility }

extension VehicleTypeLabel on VehicleType {
  String get label => switch (this) {
        VehicleType.car => 'Car',
        VehicleType.truck => 'Truck',
        VehicleType.motorcycle => 'Motorcycle',
        VehicleType.bus => 'Bus',
        VehicleType.van => 'Van',
        VehicleType.suv => 'SUV',
        VehicleType.pickup => 'Pickup',
        VehicleType.utility => 'Utility vehicle',
      };
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.name,
    required this.type,
    required this.manufacturer,
    required this.model,
    required this.year,
    required this.engine,
    required this.fuelType,
    required this.tankCapacityLitres,
    required this.referenceConsumption,
    this.seatingCapacity,
    this.payloadCapacityKg,
    this.isActive = true,
    this.licensePlate,
    this.odometerKm,
    this.odometerConfirmedKm,
  });

  final String id;
  final String name;
  final VehicleType type;
  final String manufacturer;
  final String model;
  final int year;
  final String engine;
  final String fuelType;
  final double tankCapacityLitres;
  final double referenceConsumption;
  final int? seatingCapacity;
  final double? payloadCapacityKg;
  final bool isActive;

  /// Number plate, e.g. "UAA 001A". Null for vehicles that never had one entered.
  final String? licensePlate;

  /// Tracked odometer: the last real reading plus the distance driven since (null if never known).
  final int? odometerKm;
  final int? odometerConfirmedKm;

  bool get odometerIsEstimated =>
      odometerKm != null && odometerConfirmedKm != null && odometerKm! > odometerConfirmedKm!;

  /// Name with the plate, for pickers and headings: "Hilux · UAA 001A".
  String get label => licensePlate == null || licensePlate!.isEmpty
      ? name
      : '$name · $licensePlate';

  Vehicle copyWith({
    bool? isActive,
    String? licensePlate,
    int? odometerKm,
    int? odometerConfirmedKm,
  }) =>
      Vehicle(
        id: id,
        name: name,
        type: type,
        manufacturer: manufacturer,
        model: model,
        year: year,
        engine: engine,
        fuelType: fuelType,
        tankCapacityLitres: tankCapacityLitres,
        referenceConsumption: referenceConsumption,
        seatingCapacity: seatingCapacity,
        payloadCapacityKg: payloadCapacityKg,
        isActive: isActive ?? this.isActive,
        licensePlate: licensePlate ?? this.licensePlate,
        odometerKm: odometerKm ?? this.odometerKm,
        odometerConfirmedKm: odometerConfirmedKm ?? this.odometerConfirmedKm,
      );

  String get specificationSummary =>
      '$year $manufacturer $model • ${Units.current.consumption(referenceConsumption)} • ${Units.current.volume(tankCapacityLitres, digits: 0)} tank';

  double get estimatedRangeKm =>
      tankCapacityLitres / referenceConsumption * 100;

  double fullTankCost(double pricePerLitre) =>
      tankCapacityLitres * pricePerLitre;
}
