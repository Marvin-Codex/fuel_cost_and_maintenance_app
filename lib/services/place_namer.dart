import 'dart:convert';

import 'package:http/http.dart' as http;

/// Best-effort "Road, Area" name for a coordinate (OpenStreetMap Nominatim).
/// Offline or on any failure it returns null and callers keep the plain coordinates.
class PlaceNamer {
  PlaceNamer._();

  static final Map<String, String?> _cache = {};

  static String coords(double lat, double lng) =>
      '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';

  /// "Road, Area (lat, lng)" when a name is found, otherwise just the coordinates.
  static Future<String> label(double lat, double lng) async {
    final name = await lookup(lat, lng);
    return name == null ? coords(lat, lng) : '$name (${coords(lat, lng)})';
  }

  static Future<String?> lookup(double lat, double lng) async {
    final key = '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final response = await http.get(
        Uri.https('nominatim.openstreetmap.org', '/reverse', {
          'format': 'jsonv2',
          'zoom': '16',
          'lat': '$lat',
          'lon': '$lng',
        }),
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'FuelMaintenanceApp/1.0',
        },
      ).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data is! Map) return null;
      final a = (data['address'] is Map) ? data['address'] as Map : const {};
      final area =
          a['suburb'] ?? a['village'] ?? a['town'] ?? a['city'] ?? a['county'];
      final parts = [a['road'], area]
          .where((e) => e != null && '$e'.isNotEmpty)
          .map((e) => '$e')
          .take(2)
          .toList();
      final name = parts.isNotEmpty
          ? parts.join(', ')
          : (data['display_name'] is String
              ? (data['display_name'] as String)
                  .split(',')
                  .take(2)
                  .join(',')
                  .trim()
              : null);
      final result = (name == null || name.isEmpty) ? null : name;
      _cache[key] = result;
      return result;
    } catch (_) {
      return null; // offline: do not cache, try again later
    }
  }
}
