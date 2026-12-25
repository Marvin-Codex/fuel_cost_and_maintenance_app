import 'dart:convert';

/// Price per litre for each fuel type, with history.
///
/// Petrol and diesel cost different amounts, so every fuel type has its own price.
/// A price is never rewritten: setting a new one appends an entry effective from now, so the
/// history is kept. Fuel records store their own price when logged, so changing a price here
/// only affects logs made afterwards.
class FuelPriceEntry {
  const FuelPriceEntry(this.price, this.at);
  final double price;
  final DateTime at;

  Map<String, dynamic> toJson() => {'price': price, 'at': at.toIso8601String()};
}

class FuelPriceBook {
  FuelPriceBook([Map<String, List<FuelPriceEntry>>? history])
      : _history = history ?? {};

  final Map<String, List<FuelPriceEntry>> _history;

  static const storageKey = 'fuel_price_history';

  /// Latest price for [fuelType], or null if none was ever set.
  double? current(String fuelType) => priceAt(fuelType, DateTime.now());

  /// The price that was in effect for [fuelType] at [moment].
  double? priceAt(String fuelType, DateTime moment) {
    final entries = _history[_key(fuelType)];
    if (entries == null) return null;
    FuelPriceEntry? best;
    for (final e in entries) {
      if (!e.at.isAfter(moment) && (best == null || !e.at.isBefore(best.at))) {
        best = e;
      }
    }
    return best?.price;
  }

  /// Fuel types that have a price on record.
  Iterable<String> get knownTypes => _history.keys;

  List<FuelPriceEntry> history(String fuelType) =>
      List.unmodifiable((_history[_key(fuelType)] ?? const <FuelPriceEntry>[])
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at)));

  /// Records a new price. Returns false (and adds nothing) when it equals the current one.
  bool set(String fuelType, double price, {DateTime? at}) {
    if (price <= 0 || current(fuelType) == price) return false;
    (_history[_key(fuelType)] ??= []).add(FuelPriceEntry(price, at ?? DateTime.now()));
    return true;
  }

  String toJsonString() => jsonEncode({
        for (final e in _history.entries)
          e.key: e.value.map((x) => x.toJson()).toList(),
      });

  static FuelPriceBook fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return FuelPriceBook();
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return FuelPriceBook({
        for (final e in data.entries)
          e.key: [
            for (final x in (e.value as List))
              FuelPriceEntry(
                (x['price'] as num).toDouble(),
                DateTime.parse(x['at'] as String),
              ),
          ],
      });
    } catch (_) {
      return FuelPriceBook();
    }
  }

  static String _key(String fuelType) => fuelType.trim().toLowerCase();
}
