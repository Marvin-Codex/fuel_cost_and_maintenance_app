import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/services/access.dart';

void main() {
  test('local-only mode follows the free package: one vehicle, no pro features', () {
    const access = Access.offlineLocal();
    expect(access.limitOf('vehicles'), 1);
    expect(access.limitReached('vehicles', 0), isFalse);
    expect(access.limitReached('vehicles', 1), isTrue);
    expect(access.can(Permission.costsView), isFalse);
    expect(access.can(Permission.fuelAlerts), isFalse);
    expect(access.can(Permission.tripsShare), isFalse);
    expect(access.can(Permission.analyticsExport), isFalse);
  });

  test('snapshot carries limits, read-only vehicles and expiry', () {
    final access = Access.fromSnapshot({
      'permissions': ['vehicles.view', 'costs.view'],
      'limits': {
        'vehicles': {'limit': 5, 'used': 2},
        'members': null,
        'devices': 3,
      },
      'read_only_vehicles': ['v2'],
      'plan_expires_at': '2027-01-01T00:00:00Z',
    });
    expect(access.limitOf('vehicles'), 5);
    expect(access.limitOf('members'), isNull);
    expect(access.limitReached('members', 999), isFalse);
    expect(access.limitOf('devices'), 3);
    expect(access.isVehicleReadOnly('v2'), isTrue);
    expect(access.isVehicleReadOnly('v1'), isFalse);
    expect(access.can(Permission.costsView), isTrue);
    expect(access.planExpiresAt, isNotNull);
  });

  test('plan errors have their own wording', () {
    expect(accessDeniedMessage('plan_required'), contains('package'));
    expect(accessDeniedMessage('vehicle_read_only'), contains('read-only'));
  });
}
