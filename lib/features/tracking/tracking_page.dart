import '../../widgets/offline_notice.dart';
import '../../services/units.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../widgets/insights_summary.dart';
import '../map/map_api.dart';
import '../trips/driving_insights.dart';
import '../trips/trip_insights.dart';
import 'tracker_api.dart';
import 'tracker_models.dart';

/// Remote monitoring: where every tracked vehicle is right now, and where it has been.
/// Read-only. Trackers are registered from the web dashboard.
class TrackingPage extends StatefulWidget {
  const TrackingPage({super.key, required this.api});

  final TrackerApi api;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  static const _poll = Duration(seconds: 15);
  static const _kampala = LatLng(0.3476, 32.5825);
  static const _ranges = [1, 6, 24];

  final MapController _map = MapController();
  Timer? _timer;
  List<Tracker> _trackers = const [];
  bool _loading = true;
  String? _error;
  String? _trailVehicle;
  List<LatLng> _trail = const [];
  String? _trailNote;
  int _trailSeq = 0;
  int _trailHours = 1;
  TripInsights? _insights;
  bool _fittedOnce = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(_poll, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final fleet = await widget.api.fleet();
      if (!mounted) return;
      setState(() {
        _trackers = fleet;
        _loading = false;
        _error = null;
      });
      _fitFirstTime();
      // A route on screen follows the live positions, insights included.
      final vehicle = _trailVehicle;
      if (vehicle != null) {
        for (final t in fleet) {
          if (t.vehicleId == vehicle) {
            _showTrail(t, _trailHours, quiet: true);
            break;
          }
        }
      }
    } on MapApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.isOffline ? 'No connection. Showing the last known positions.' : e.message;
      });
    }
  }

  void _fitFirstTime() {
    if (_fittedOnce) return;
    final points = [for (final t in _trackers) if (t.last != null) t.last!.point];
    if (points.isEmpty) return;
    _fittedOnce = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (points.length == 1) {
        _map.move(points.first, 15);
      } else {
        _map.fitCamera(CameraFit.coordinates(
            coordinates: points, padding: const EdgeInsets.all(48), maxZoom: 16));
      }
    });
  }

  Future<void> _showTrail(Tracker tracker, int hours, {bool quiet = false}) async {
    final vehicle = tracker.vehicleId;
    if (vehicle == null) return;
    final seq = ++_trailSeq;
    if (!quiet) setState(() => _trailNote = 'Loading route…');
    try {
      final to = DateTime.now();
      final points = await widget.api.history(vehicle,
          from: to.subtract(Duration(hours: hours)), to: to);
      if (!mounted || seq != _trailSeq) return;
      final line = [for (final p in points) p.point];
      setState(() {
        _trailVehicle = vehicle;
        _trail = line;
        _trailHours = hours;
        _insights = computeInsights(
          [for (final p in points) Fix(p.point.latitude, p.point.longitude, p.observedAt, p.speedKmh)],
          distanceKm: pathDistanceKm([for (final p in points) Fix(p.point.latitude, p.point.longitude, p.observedAt)]),
        );
        _trailNote = line.isEmpty ? 'No movement recorded in the last $hours h.' : null;
      });
      if (line.length > 1 && !quiet) {
        _map.fitCamera(CameraFit.coordinates(
            coordinates: line, padding: const EdgeInsets.all(48), maxZoom: 17));
      }
    } on MapApiException catch (e) {
      if (mounted && seq == _trailSeq) setState(() => _trailNote = e.message);
    }
  }

  Color _color(TrackerState s, ColorScheme scheme) => switch (s) {
        TrackerState.moving => const Color(0xFF16A34A),
        TrackerState.idle => const Color(0xFFD97706),
        TrackerState.offline => scheme.outline,
      };

  String _label(Tracker t) => switch (t.state) {
        TrackerState.moving =>
          'Moving${t.last?.speedKmh != null ? ' · ${Units.current.speed(t.last!.speedKmh!)}' : ''}',
        TrackerState.idle => 'Idle',
        TrackerState.offline => 'Offline',
      };

  String _ago(DateTime? at) {
    if (at == null) return 'no signal yet';
    final s = DateTime.now().difference(at).inSeconds.clamp(0, 1 << 31);
    if (s < 60) return 'just now';
    if (s < 3600) return '${(s / 60).round()} min ago';
    if (s < 86400) return '${(s / 3600).round()} h ago';
    return '${(s / 86400).round()} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final located = [for (final t in _trackers) if (t.last != null) t];
    return Column(
      children: [
        const OfflineBanner('Fleet tracking', margin: EdgeInsets.fromLTRB(12, 8, 12, 0)),
        if (_error != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: TextStyle(color: scheme.onErrorContainer)),
          ),
        Expanded(
          flex: 5,
          child: FlutterMap(
            mapController: _map,
            options: const MapOptions(initialCenter: _kampala, initialZoom: 12),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'fuel_cost_and_maintenance_app',
              ),
              if (_trail.length > 1)
                PolylineLayer(polylines: [
                  Polyline(points: _trail, strokeWidth: 4, color: scheme.primary),
                ]),
              MarkerLayer(markers: [
                for (final t in located)
                  Marker(
                    point: t.last!.point,
                    width: 30,
                    height: 30,
                    child: Tooltip(
                      message: '${t.title}: ${_label(t)}',
                      child: Container(
                        decoration: BoxDecoration(
                          color: _color(t.state, scheme),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)],
                        ),
                      ),
                    ),
                  ),
              ]),
              const RichAttributionWidget(attributions: [
                TextSourceAttribution('OpenStreetMap contributors'),
              ]),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _trackers.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No trackers yet. Add one from the web dashboard (each tracker is fitted to a vehicle) to see your vehicles live here.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      children: [
                        if (_trailNote != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Text(_trailNote!),
                          ),
                        if (_trailVehicle != null && _insights != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: InsightsSummary(insights: _insights!, limit: 5),
                          ),
                        for (final t in _trackers)
                          ListTile(
                            leading: CircleAvatar(
                              radius: 8,
                              backgroundColor: _color(t.state, scheme),
                            ),
                            title: Text(t.title),
                            subtitle: Text(t.vehicleId == null
                                ? 'Not fitted to a vehicle - choose one on the web dashboard'
                                : '${_label(t)} · ${_ago(t.last?.observedAt)}'),
                            onTap: t.last == null ? null : () => _map.move(t.last!.point, 16),
                            trailing: t.vehicleId == null
                                ? null
                                : PopupMenuButton<int>(
                                    tooltip: 'Show route',
                                    icon: Icon(
                                        _trailVehicle == t.vehicleId && _trail.length > 1
                                            ? Icons.route
                                            : Icons.timeline),
                                    onSelected: (hours) => hours == 0
                                        ? setState(() {
                                            _trailVehicle = null;
                                            _trail = const [];
                                            _insights = null;
                                            _trailNote = null;
                                          })
                                        : _showTrail(t, hours),
                                    itemBuilder: (_) => [
                                      for (final h in _ranges)
                                        PopupMenuItem(value: h, child: Text('Route, last $h h')),
                                      if (_trailVehicle == t.vehicleId)
                                        const PopupMenuItem(value: 0, child: Text('Clear route')),
                                    ],
                                  ),
                          ),
                      ],
                    ),
        ),
      ],
    );
  }
}
