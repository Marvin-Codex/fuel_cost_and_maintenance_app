import '../map/map_api.dart';
import 'tracker_models.dart';

/// Read side of the tracker API (registering trackers is done on the web dashboard).
class TrackerApi {
  TrackerApi(this._api);

  final MapApi _api;

  /// Latest position and state of every tracker the signed-in user may see.
  Future<List<Tracker>> fleet() async {
    final data = await _api.call('GET', '/api/v1/trackers/fleet/');
    return (data as List)
        .whereType<Map<String, dynamic>>()
        .map(Tracker.fromJson)
        .toList();
  }

  /// Recorded positions of [vehicleId] from [from] to [to], oldest first.
  Future<List<TrackPoint>> history(
    String vehicleId, {
    required DateTime from,
    DateTime? to,
  }) async {
    final data = await _api.call('GET', '/api/v1/trackers/history/', query: {
      'vehicle': vehicleId,
      'from': from.toUtc().toIso8601String(),
      if (to != null) 'to': to.toUtc().toIso8601String(),
    });
    return ((data as Map<String, dynamic>)['positions'] as List)
        .map(TrackPoint.tryParse)
        .whereType<TrackPoint>()
        .toList();
  }
}
