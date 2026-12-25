import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/services/units.dart';

void main() {
  const mi = Units.imperial();
  const km = Units.metric();

  test('metric is unchanged', () {
    expect(km.distance(100), '100 km');
    expect(km.volume(40), '40.0 L');
    expect(km.consumption(8), '8.0 L/100 km');
    expect(km.speed(60), '60 km/h');
    expect(km.toKm(5), 5);
  });

  test('imperial display', () {
    expect(mi.distance(160.9344), '100 mi');
    expect(mi.volume(3.785411784), '1.0 gal');
    expect(mi.speed(96.56064), '60 mph');
    expect(mi.consumption(8), '29.4 mpg');
    expect(mi.pricePerVolume(1), '3.79/gal');
  });

  test('inputs round-trip back to metric', () {
    for (final v in [1.0, 12.5, 100.0]) {
      expect(mi.toKm(mi.distanceValue(v)), closeTo(v, 1e-9));
      expect(mi.toLitres(mi.volumeValue(v)), closeTo(v, 1e-9));
      expect(mi.toPricePerLitre(mi.pricePerVolumeValue(v)), closeTo(v, 1e-9));
    }
    expect(mi.toLPer100Km(mi.consumptionValue(8)!), closeTo(8, 1e-6));
  });

  test('fromName defaults to metric', () {
    expect(Units.fromName('imperial').imperial, isTrue);
    expect(Units.fromName(null).imperial, isFalse);
  });
}
