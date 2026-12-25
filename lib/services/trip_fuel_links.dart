import 'dart:convert';

import 'local_vehicle_store.dart';

/// Which refills belong to which trip, kept on the phone (fuel id → the trip's client id).
///
/// A refill can be logged before the trip exists on the server, so the link waits here and the
/// sync service attaches it once both records are uploaded.
class TripFuelLinks {
  TripFuelLinks(this._settings);

  static const storageKey = 'trip_fuel_links';
  final LocalVehicleStore _settings;

  static Map<String, String> decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return {};
      return {for (final e in data.entries) e.key.toString(): e.value.toString()};
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, String>> all() async => decode(await _settings.setting(storageKey));

  Future<void> _save(Map<String, String> links) =>
      _settings.putSetting(storageKey, jsonEncode(links));

  Future<void> link(String fuelId, String tripClientId) async {
    final links = await all();
    links[fuelId] = tripClientId;
    await _save(links);
  }

  Future<void> remove(String fuelId) async {
    final links = await all();
    if (links.remove(fuelId) != null) await _save(links);
  }

  Future<void> rekey(String oldId, String newId) async {
    final links = await all();
    final trip = links.remove(oldId);
    if (trip == null) return;
    links[newId] = trip;
    await _save(links);
  }

  Future<List<String>> fuelIdsFor(String tripClientId) async => [
        for (final e in (await all()).entries)
          if (e.value == tripClientId) e.key
      ];
}
