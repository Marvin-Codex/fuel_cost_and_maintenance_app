/// Display units. Everything is stored metric (km, litres, km/h, L/100 km, price per litre);
/// values are converted only where they are shown or typed.
class Units {
  const Units._(this.imperial);
  const Units.metric() : imperial = false;
  const Units.imperial() : imperial = true;

  factory Units.fromName(String? name) =>
      name == 'imperial' ? const Units.imperial() : const Units.metric();

  /// The app-wide setting; main.dart updates it when preferences change.
  static Units current = const Units.metric();

  final bool imperial;

  static const kmPerMile = 1.609344;
  static const litresPerGallon = 3.785411784; // US gallon
  static const _mpgFactor = 235.214583;

  String get distanceUnit => imperial ? 'mi' : 'km';
  String get volumeUnit => imperial ? 'gal' : 'L';
  String get speedUnit => imperial ? 'mph' : 'km/h';
  String get consumptionUnit => imperial ? 'mpg' : 'L/100 km';
  String get pricePerVolumeUnit => imperial ? '/gal' : '/L';

  // ---- conversions (metric → display)
  double distanceValue(double km) => imperial ? km / kmPerMile : km;
  double volumeValue(double litres) => imperial ? litres / litresPerGallon : litres;
  double speedValue(double kmh) => imperial ? kmh / kmPerMile : kmh;
  double pricePerVolumeValue(double perLitre) =>
      imperial ? perLitre * litresPerGallon : perLitre;

  /// L/100 km → mpg (imperial) or unchanged. Returns null for a non-positive figure.
  double? consumptionValue(double lPer100Km) {
    if (!imperial) return lPer100Km;
    return lPer100Km > 0 ? _mpgFactor / lPer100Km : null;
  }

  // ---- inverse (typed value → metric)
  double toKm(double shown) => imperial ? shown * kmPerMile : shown;
  double toLitres(double shown) => imperial ? shown * litresPerGallon : shown;
  double toKmh(double shown) => imperial ? shown * kmPerMile : shown;
  double toPricePerLitre(double shown) =>
      imperial ? shown / litresPerGallon : shown;
  double toLPer100Km(double shown) =>
      imperial ? (shown > 0 ? _mpgFactor / shown : 0) : shown;

  // ---- formatted strings
  String distance(num km, {int digits = 0}) =>
      '${distanceValue(km.toDouble()).toStringAsFixed(digits)} $distanceUnit';
  String volume(num litres, {int digits = 1}) =>
      '${volumeValue(litres.toDouble()).toStringAsFixed(digits)} $volumeUnit';
  String speed(num kmh, {int digits = 0}) =>
      '${speedValue(kmh.toDouble()).toStringAsFixed(digits)} $speedUnit';
  String consumption(num lPer100Km, {int digits = 1}) {
    final v = consumptionValue(lPer100Km.toDouble());
    return v == null ? '— $consumptionUnit' : '${v.toStringAsFixed(digits)} $consumptionUnit';
  }

  String pricePerVolume(num perLitre, {int digits = 2}) =>
      '${pricePerVolumeValue(perLitre.toDouble()).toStringAsFixed(digits)}$pricePerVolumeUnit';

  /// Typed whole-number distance (in display units) → whole km as text; unparsable text is
  /// returned unchanged so the caller's validator can report it.
  String kmText(String raw) {
    final v = int.tryParse(raw.trim());
    return v == null ? raw : toKm(v.toDouble()).round().toString();
  }

  /// A stored km figure as the whole number shown in a text field.
  String distanceText(num km) => distanceValue(km.toDouble()).round().toString();
}
