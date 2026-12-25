import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/services/trip_fuel_links.dart';

void main() {
  test('decode reads a stored link map and tolerates junk', () {
    expect(TripFuelLinks.decode('{"f1":"trip-1","f2":"trip-2"}'),
        {'f1': 'trip-1', 'f2': 'trip-2'});
    expect(TripFuelLinks.decode(null), isEmpty);
    expect(TripFuelLinks.decode(''), isEmpty);
    expect(TripFuelLinks.decode('not json'), isEmpty);
    expect(TripFuelLinks.decode('[1,2]'), isEmpty);
  });
}
