import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/models/fuel_record.dart';
import 'package:fuel_cost_and_maintenance_app/services/record_ids.dart';

void main() {
  test('new ids are valid, unique UUIDs', () {
    final ids = {for (var i = 0; i < 200; i++) newUuid()};
    expect(ids.length, 200);
    for (final id in ids) {
      expect(isUuid(id), isTrue);
      expect(id[14], '4'); // version 4
    }
  });

  test('legacy local ids are not UUIDs', () {
    expect(isUuid('fuel-3'), isFalse);
    expect(isUuid('maintenance-1767000000000'), isFalse);
    expect(isUuid('5a6c1a2e-3f0b-4f77-9d2a-0f3b6c1d9e01'), isTrue);
  });

  test('fuel record: odometer is optional and edits keep the id', () {
    const record = FuelRecord(
      id: 'a',
      vehicleId: 'v',
      litres: 40,
      cost: 200000,
      odometer: 0,
    );
    expect(record.hasOdometer, isFalse);
    expect(record.costPerLitre, 5000);
    final edited = record.copyWith(litres: 20, cost: 100000, odometer: 12000);
    expect(edited.id, 'a');
    expect(edited.hasOdometer, isTrue);
    expect(edited.costPerLitre, 5000);
    expect(FuelRecord.totalCost([record, edited]), 300000);
  });
}
