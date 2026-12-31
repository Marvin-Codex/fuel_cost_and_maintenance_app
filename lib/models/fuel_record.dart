class FuelRecord {
  const FuelRecord({
    required this.id,
    required this.vehicleId,
    required this.litres,
    required this.cost,
    required this.odometer,
    this.filledAt,
    this.station = '',
    this.receiptReference = '',
    this.notes = '',
  });

  final String id;
  final String vehicleId;
  final double litres;
  final double cost;
  /// Dashboard reading in km; 0 means it was not recorded (the reading is optional).
  final double odometer;
  final DateTime? filledAt;
  // Optional details.
  final String station;
  final String receiptReference;
  final String notes;

  bool get hasOdometer => odometer > 0;

  FuelRecord copyWith({
    String? vehicleId,
    double? litres,
    double? cost,
    double? odometer,
    DateTime? filledAt,
    String? station,
    String? receiptReference,
    String? notes,
  }) =>
      FuelRecord(
        id: id,
        vehicleId: vehicleId ?? this.vehicleId,
        litres: litres ?? this.litres,
        cost: cost ?? this.cost,
        odometer: odometer ?? this.odometer,
        filledAt: filledAt ?? this.filledAt,
        station: station ?? this.station,
        receiptReference: receiptReference ?? this.receiptReference,
        notes: notes ?? this.notes,
      );

  double get costPerLitre => litres > 0 ? cost / litres : 0;

  static double totalCost(Iterable<FuelRecord> records) => records.fold(
        0,
        (total, record) =>
            total +
            (record.cost.isFinite && record.cost >= 0 ? record.cost : 0),
      );

  static double averageCostPerLitre(Iterable<FuelRecord> records) {
    var litres = 0.0;
    var cost = 0.0;
    for (final record in records) {
      if (record.litres > 0 &&
          record.litres.isFinite &&
          record.cost >= 0 &&
          record.cost.isFinite) {
        litres += record.litres;
        cost += record.cost;
      }
    }
    return litres > 0 ? cost / litres : 0;
  }
}
