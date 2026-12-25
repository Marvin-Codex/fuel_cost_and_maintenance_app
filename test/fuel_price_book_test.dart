import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/services/fuel_price_book.dart';

void main() {
  test('each fuel type keeps its own price and history', () {
    final book = FuelPriceBook();
    final t0 = DateTime(2026, 1, 1);
    expect(book.set('petrol', 5000, at: t0), isTrue);
    expect(book.set('diesel', 4800, at: t0), isTrue);
    expect(book.set('petrol', 5200, at: DateTime(2026, 6, 1)), isTrue);
    expect(book.current('petrol'), 5200);
    expect(book.current('Diesel'), 4800);
    expect(book.priceAt('petrol', DateTime(2026, 3, 1)), 5000);
    expect(book.history('petrol').length, 2);
    expect(book.current('lpg'), isNull);
  });

  test('an unchanged price adds no entry; storage round-trips', () {
    final book = FuelPriceBook()..set('petrol', 5000, at: DateTime(2026, 1, 1));
    expect(book.set('petrol', 5000), isFalse);
    final copy = FuelPriceBook.fromJsonString(book.toJsonString());
    expect(copy.history('petrol').length, 1);
    expect(copy.current('petrol'), 5000);
    expect(FuelPriceBook.fromJsonString('garbage').current('petrol'), isNull);
  });
}
