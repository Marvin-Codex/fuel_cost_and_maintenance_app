import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/database/app_database.dart';

void main() {
  test('probe native db open', () async {
    final db = AppDatabase();
    try {
      final rows = await db.select(db.vehicles).get();
      // ignore: avoid_print
      print('DB OPENED, rows=' + rows.length.toString());
    } catch (e) {
      // ignore: avoid_print
      print('DB FAILED: ' + e.toString());
      rethrow;
    } finally {
      await db.close();
    }
  });
}
