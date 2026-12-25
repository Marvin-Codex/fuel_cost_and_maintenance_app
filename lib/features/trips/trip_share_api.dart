import '../map/map_api.dart';

/// A read-only public link to a trip's trail (`/api/v1/trips/{id}/shares/`).
class TripShare {
  const TripShare({
    required this.id,
    required this.expiresAt,
    required this.active,
    required this.viewCount,
    this.url,
  });

  final String id;
  final DateTime expiresAt;
  final bool active;
  final int viewCount;

  /// Only present right after creating the link; the server never shows it again.
  final String? url;

  static TripShare? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final exp = DateTime.tryParse('${raw['expires_at']}');
    if (id is! String || exp == null) return null;
    return TripShare(
      id: id,
      expiresAt: exp,
      active: raw['active'] == true,
      viewCount: int.tryParse('${raw['view_count'] ?? 0}') ?? 0,
      url: raw['url'] as String?,
    );
  }
}

class TripShareApi {
  TripShareApi(this._api);
  final MapApi _api;

  Future<List<TripShare>> list(String tripId) async {
    final data = await _api.call('GET', '/api/v1/trips/$tripId/shares/');
    return [
      if (data is List)
        for (final item in data)
          if (TripShare.tryParse(item) != null) TripShare.tryParse(item)!,
    ];
  }

  Future<TripShare> create(
    String tripId, {
    required int hours,
    bool trimEnds = true,
    bool showPlaces = false,
  }) async {
    final data = await _api.call('POST', '/api/v1/trips/$tripId/shares/',
        body: {
          'expires_in_hours': hours,
          'trim_ends': trimEnds,
          'show_places': showPlaces,
        });
    final share = TripShare.tryParse(data);
    if (share == null) throw MapApiException('Could not create the link.');
    return share;
  }

  Future<void> revoke(String tripId, String shareId) =>
      _api.call('DELETE', '/api/v1/trips/$tripId/shares/$shareId/');
}
