import '../database/app_database.dart';

/// Empties every table in the on-phone database (including the ones created outside Drift's
/// schema), so nothing of a deleted account stays on the device. Tables are kept; only rows go.
Future<void> wipeLocalData(AppDatabase db) async {
  final tables = await db
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'")
      .get();
  await db.transaction(() async {
    for (final row in tables) {
      final name = row.read<String>('name').replaceAll('"', '');
      await db.customStatement('DELETE FROM "$name"');
    }
  });
}
