import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/services/trusted_clock.dart';

void main() {
  test('never runs backwards and flags tampering until a server sync', () {
    var device = DateTime.utc(2026, 1, 10);
    final clock = TrustedClock(source: () => device);
    expect(clock.now(), DateTime.utc(2026, 1, 10));
    device = DateTime.utc(2026, 2, 1);
    expect(clock.now(), DateTime.utc(2026, 2, 1));
    expect(clock.tampered, isFalse);

    device = DateTime.utc(2026, 1, 5); // wound back
    expect(clock.now(), DateTime.utc(2026, 2, 1));
    expect(clock.tampered, isTrue);

    clock.anchor(DateTime.utc(2026, 2, 2)); // server says so
    expect(clock.tampered, isFalse);
    device = DateTime.utc(2026, 2, 2, 0, 1);
    expect(clock.now(), DateTime.utc(2026, 2, 2, 0, 1));
  });

  test('small clock jitter is tolerated', () {
    var device = DateTime.utc(2026, 1, 10, 12);
    final clock = TrustedClock(source: () => device)..now();
    device = DateTime.utc(2026, 1, 10, 11, 58);
    clock.now();
    expect(clock.tampered, isFalse);
  });
}
