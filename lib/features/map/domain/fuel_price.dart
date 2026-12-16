/// Fuel price source enum
enum FuelPriceSource { user, stationApi, official, imported }

/// Fuel price report model
class MapFuelPriceReport {
  final String id;
  final String placeId;
  final String fuelType;
  final double price;
  final String currency;
  final String reportedBy;
  final DateTime reportedAt;
  final String clientId;
  final DateTime serverUpdatedAt;

  const MapFuelPriceReport({
    required this.id,
    required this.placeId,
    required this.fuelType,
    required this.price,
    required this.currency,
    required this.reportedBy,
    required this.reportedAt,
    required this.clientId,
    required this.serverUpdatedAt,
  });

  factory MapFuelPriceReport.fromJson(Map<String, dynamic> json) =>
      MapFuelPriceReport(
        id: json['id'] as String,
        placeId: json['place'] as String? ?? json['place_id'] as String,
        fuelType: json['fuel_type'] as String,
        price: (json['price'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'USD',
        reportedBy: json['reported_by'] as String,
        reportedAt: DateTime.parse(json['reported_at'] as String),
        clientId: json['client_id'] as String,
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'place': placeId,
        'fuel_type': fuelType,
        'price': price,
        'currency': currency,
        'reported_by': reportedBy,
        'reported_at': reportedAt.toIso8601String(),
        'client_id': clientId,
        'server_updated_at': serverUpdatedAt.toIso8601String(),
      };
}