import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/vehicles/odometer_tracking.dart';

void main() {
  final t = DateTime(2026, 1, 1);
  OdometerState state(int km, int confirmed, [double f = 1.0]) =>
      OdometerState(km: km, confirmedKm: confirmed, factor: f);

  test('estimated distance moves the odometer but not the confirmed reading', () {
    final s = withEstimatedDistance(state(1000, 1000), 42.4, t);
    expect(s.km, 1042);
    expect(s.confirmedKm, 1000);
    expect(s.isEstimated, isTrue);
  });

  test('a real reading may correct the estimate down', () {
    final s = applyReading(state(1100, 1000), 1090, t)!;
    expect(s.km, 1090);
    expect(s.confirmedKm, 1090);
    expect(s.isEstimated, isFalse);
  });

  test('a reading below the confirmed one is refused', () {
    expect(applyReading(state(1100, 1000), 999, t), isNull);
    expect(validateReading(state(1100, 1000), '999'), isNotNull);
    expect(validateReading(state(1100, 1000), '1000'), isNull);
    expect(validateReading(null, 'abc'), isNotNull);
  });

  test('learns the distance factor from readings', () {
    final s = applyReading(state(1100, 1000), 1120, t)!;
    expect(s.factor, closeTo(1.1, 0.0001));
    expect(withEstimatedDistance(s, 100, t).km, 1230);
  });

  test('absurd ratios are clamped', () {
    final s = applyReading(state(1100, 1000), 2000, t)!;
    expect(s.factor, closeTo(1.125, 0.0001));
  });

  test('no learning below 20 km of estimate', () {
    final s = applyReading(state(1010, 1000), 1100, t)!;
    expect(s.factor, 1.0);
  });
}
