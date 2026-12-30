import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fuel_cost_and_maintenance_app/services/gps_noise_filter.dart';

GpsFix fix(double lat, double lng, int sec, {double acc = 8, double? speed}) => GpsFix(
      point: LatLng(lat, lng),
      time: DateTime(2026, 1, 1, 12, 0, sec),
      accuracyM: acc,
      speedMps: speed,
    );

void main() {
  test('wrong first fix that is corrected a moment later never becomes the start', () {
    final f = GpsNoiseFilter();
    // A cell-tower guess 1.2 km away, then the real position repeated while parked.
    expect(f.add(fix(0.3600, 32.5900, 0, acc: 30)), GpsVerdict.warmingUp);
    expect(f.add(fix(0.3500, 32.5800, 3, speed: 0)), GpsVerdict.warmingUp);
    expect(f.add(fix(0.35001, 32.58001, 6, speed: 0)), GpsVerdict.accept);
    // Still parked: more wobble adds no movement.
    expect(f.add(fix(0.35003, 32.58002, 9, speed: 0)), GpsVerdict.drift);
  });

  test('poor accuracy fixes are ignored', () {
    final f = GpsNoiseFilter();
    expect(f.add(fix(0.35, 32.58, 0, acc: 300)), GpsVerdict.poorAccuracy);
    expect(f.started, isFalse);
  });

  test('a sudden leap while moving is rejected and does not add distance', () {
    final f = GpsNoiseFilter();
    f.add(fix(0.3500, 32.5800, 0, speed: 10));
    f.add(fix(0.35003, 32.58003, 3, speed: 10)); // confirms by agreement
    expect(f.add(fix(0.3503, 32.5803, 6, speed: 10)), GpsVerdict.accept);
    expect(f.add(fix(0.3700, 32.6000, 9, speed: 10)), GpsVerdict.jump);
    expect(f.add(fix(0.3506, 32.5806, 12, speed: 10)), GpsVerdict.accept);
  });

  test('three agreeing fixes at a new place are accepted (e.g. after a tunnel)', () {
    final f = GpsNoiseFilter();
    f.add(fix(0.3500, 32.5800, 0));
    f.add(fix(0.35001, 32.58001, 3));
    expect(f.add(fix(0.3700, 32.6000, 6)), GpsVerdict.jump);
    expect(f.add(fix(0.37001, 32.60001, 9)), GpsVerdict.jump);
    expect(f.add(fix(0.37002, 32.60002, 12)), GpsVerdict.accept);
  });

  test('normal driving passes through', () {
    final f = GpsNoiseFilter();
    var lat = 0.35;
    f.add(fix(lat, 32.58, 0, speed: 12));
    var accepted = 0;
    for (var i = 1; i <= 10; i++) {
      lat += 0.00032; // about 35 m per 3 s = 12 m/s
      if (f.add(fix(lat, 32.58, i * 3, speed: 12)) == GpsVerdict.accept) accepted++;
    }
    expect(accepted, 10);
  });
}
