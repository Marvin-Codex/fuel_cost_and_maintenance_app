import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../features/trips/road_snap.dart';
import '../features/map/map_api.dart';
import '../features/trips/track_stats.dart';
import '../features/trips/trip_share_api.dart';
import '../features/trips/trip_insights.dart';
import '../models/gps_point.dart';
import '../models/trip.dart';
import '../services/api_service.dart';
import '../services/local_gps_store.dart';
import '../widgets/share_trip_sheet.dart';
import '../widgets/upgrade_prompt.dart';
import '../services/units.dart';

/// Replays a recorded trip: stats, the full trail, and play / pause / reverse / seek.
class TripReplayPage extends StatefulWidget {
  const TripReplayPage({
    super.key,
    required this.trip,
    required this.gpsStore,
    this.api,
    this.canShare = false,
    this.shareLocked = false,
  });

  final Trip trip;
  final LocalGpsStore gpsStore;

  /// Used to fetch the trail of trips recorded elsewhere (e.g. on the web).
  final ApiService? api;

  /// Whether this person may create public links (needs the trips.edit permission).
  final bool canShare;

  /// The role may share but the package does not include it: show an upgrade prompt instead.
  final bool shareLocked;

  @override
  State<TripReplayPage> createState() => _TripReplayPageState();
}

class _TripReplayPageState extends State<TripReplayPage> {
  static const _speeds = [1, 5, 10, 30, 60];
  static const _step = 10000.0;

  List<GpsPoint> _points = const [];
  List<SnappedGap> _snapped = const [];
  TrackStats _stats = TrackStats.compute(const []);
  TripInsights? _insights;
  TripFuel? _fuel;
  bool _loading = true;
  String? _error;

  double _now = 0; // ms since the first point
  int _dir = 0; // -1 reverse, 0 paused, 1 forward
  int _speed = 10;
  bool _follow = true;
  Timer? _timer;
  DateTime _last = DateTime.now();
  final _map = MapController();
  final _scroll = ScrollController();

  double get _total => _points.length < 2
      ? 0
      : _points.last.timestamp
          .difference(_points.first.timestamp)
          .inMilliseconds
          .toDouble();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Sparse stretches (points >300 m apart) are redrawn along real roads, in orange, and the
  /// banner above the map says where. Dense trails are left exactly as recorded.
  Future<void> _snapSparseGaps(List<GpsPoint> pts) async {
    final api = widget.api;
    if (api == null || findTrailGaps(pts).isEmpty) return;
    final snapped = await snapTrailGaps(api, pts);
    if (!mounted || snapped.isEmpty) return;
    setState(() => _snapped = snapped);
  }

  String _gapLabel(SnappedGap g) =>
      '${_clock(g.from)}–${_clock(g.to)} · ${Units.current.distance(g.roadMeters / 1000, digits: 1)} by road';

  Widget _snapBanner() {
    final total = _snapped.fold<double>(0, (t, g) => t + g.roadMeters) / 1000;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.withOpacity(0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Road-snapped: GPS points were sparse in ${_snapped.length} '
          'stretch${_snapped.length == 1 ? '' : 'es'} '
          '(${Units.current.distance(total, digits: 1)} in total), so those parts are '
          'drawn along the roads in orange. The recorded distance is unchanged.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        for (final g in _snapped)
          InkWell(
            onTap: () => _map.fitCamera(CameraFit.coordinates(
                coordinates: g.path,
                padding: const EdgeInsets.all(40),
                maxZoom: 17)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(Icons.alt_route_rounded,
                    size: 14, color: Colors.orange),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(_gapLabel(g),
                        style: Theme.of(context).textTheme.bodySmall)),
                const Icon(Icons.chevron_right, size: 16),
              ]),
            ),
          ),
      ]),
    );
  }

  Future<void> _load() async {
    try {
      var pts =
          sortByTime(await widget.gpsStore.getPointsForTrip(widget.trip.id));
      TripInsights? insights;
      TripFuel? fuel;
      if (widget.api != null) {
        // Insights (and the trail of trips recorded elsewhere) come from the server.
        try {
          final data = await MapApi(widget.api!)
              .call('GET', '/api/v1/trips/${widget.trip.id}/track/');
          if (data is Map) {
            insights = TripInsights.tryParse(data['insights']);
            fuel = TripFuel.tryParse(data['fuel']);
            if (pts.length < 2) pts = parseTrackPoints(data['points']);
          }
        } catch (_) {
          // Offline or not yet synced: fall back to the local trail alone.
          if (pts.length < 2) rethrow;
        }
      }
      if (!mounted) return;
      setState(() {
        _points = pts;
        _stats = TrackStats.compute(pts);
        _insights = insights;
        _fuel = fuel;
        _loading = false;
      });
      _snapSparseGaps(pts);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not load the trail. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  void _setDir(int dir) {
    if (_points.length < 2) return;
    if (dir == 1 && _now >= _total) _now = 0;
    if (dir == -1 && _now <= 0) _now = _total;
    _timer?.cancel();
    _dir = dir;
    if (dir != 0) {
      _last = DateTime.now();
      _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    }
    setState(() {});
  }

  void _tick() {
    final t = DateTime.now();
    final dt = t.difference(_last).inMilliseconds;
    _last = t;
    var next = _now + _dir * dt * _speed;
    if (next >= _total) {
      next = _total;
      _timer?.cancel();
      _dir = 0;
    } else if (next <= 0) {
      next = 0;
      _timer?.cancel();
      _dir = 0;
    }
    _seek(next);
  }

  void _seek(double ms) {
    final v = ms.clamp(0.0, _total).toDouble();
    setState(() => _now = v);
    if (_follow && _points.length >= 2) {
      final pos = positionAtOffset(_points, v);
      _map.move(LatLng(pos.lat, pos.lng), _map.camera.zoom);
    }
  }

  void _jumpToRow(int i) {
    _setDir(0);
    _seek(_points[i]
        .timestamp
        .difference(_points.first.timestamp)
        .inMilliseconds
        .toDouble());
  }

  String _clock(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }

  String _dateTime(DateTime? d) {
    if (d == null) return '—';
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year} ${_clock(d)}';
  }

  String _dur(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  Widget _stat(String label, String value) => Padding(
        padding: const EdgeInsets.only(right: 18, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _fuelBlock(TripFuel f) {
    final source = f.baselineSource == 'refills' ? 'refills' : 'past trips';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Wrap(children: [
        _stat(f.estimated ? 'Fuel (estimated)' : 'Fuel used',
            Units.current.volume(f.liters!)),
        _stat('Efficiency',
            '${Units.current.consumption(f.lPer100Km!)}${f.kmPerL == null || Units.current.imperial ? '' : ' · ${f.kmPerL!.toStringAsFixed(1)} km/L'}'),
        if (f.cost != null) _stat('Fuel cost', 'UGX ${f.cost!.round()}'),
        if (f.vsBaselinePercent != null)
          _stat('Vs usual',
              '${f.vsBaselinePercent! > 0 ? '+' : ''}${f.vsBaselinePercent!.toStringAsFixed(1)}%'),
        if (f.estimated)
          Text('Estimated from this vehicle\'s $source.',
              style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  Widget _insightsBlock(TripInsights ins) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(children: [
            _stat(
                'Driving score', ins.score == null ? '—' : '${ins.score}/100'),
            _stat('Harsh braking', '${ins.harshBraking}'),
            _stat('Harsh accel.', '${ins.harshAcceleration}'),
            _stat('Speeding', '${ins.speeding}'),
            _stat('Idling',
                '${_dur(Duration(seconds: ins.idleSeconds))} (${ins.idleStops})'),
          ]),
          if (ins.events.isNotEmpty)
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final e in ins.events)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text('${e.label} · ${_clock(e.timestamp)}'),
                        onPressed: () {
                          _setDir(0);
                          _seek(e.offsetSeconds * 1000);
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _load();
              },
              child: const Text('Retry'),
            ),
          ]),
        ),
      );
    }
    if (_points.length < 2) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No trail was saved for this trip, so there is nothing to replay.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final all = _points.map((p) => LatLng(p.latitude, p.longitude)).toList();
    final idx = indexAtOffset(_points, _now);
    final pos = positionAtOffset(_points, _now);
    final here = LatLng(pos.lat, pos.lng);
    final walked = [...all.take(idx + 1), here];
    final cur = _points[idx];
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(children: [
              _stat('Date', _dateTime(_stats.startedAt).split(' ').first),
              _stat('Started', _clock(_stats.startedAt!)),
              _stat('Ended', _clock(_stats.endedAt!)),
              _stat('Duration', _dur(_stats.duration)),
              _stat('Distance',
                  Units.current.distance(_stats.distanceKm, digits: 2)),
              _stat('Avg speed',
                  Units.current.speed(_stats.avgSpeedKmh, digits: 1)),
              _stat('Moving avg',
                  Units.current.speed(_stats.movingSpeedKmh, digits: 1)),
              _stat('Top speed',
                  Units.current.speed(_stats.maxSpeedKmh, digits: 1)),
              _stat('Stopped', _dur(_stats.stopped)),
              _stat('Points', '${_stats.pointCount}'),
            ]),
          ),
        ),
        if (_fuel != null && _fuel!.hasValue) _fuelBlock(_fuel!),
        if (_insights != null) _insightsBlock(_insights!),
        if (_snapped.isNotEmpty) _snapBanner(),
        SizedBox(
          height: 240,
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCameraFit: CameraFit.coordinates(
                coordinates: all,
                padding: const EdgeInsets.all(32),
                maxZoom: 17,
              ),
              maxZoom: 18,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && _follow) setState(() => _follow = false);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'fuel_cost_and_maintenance_app',
              ),
              PolylineLayer(polylines: [
                Polyline(points: all, strokeWidth: 4, color: Colors.grey),
                Polyline(points: walked, strokeWidth: 5, color: primary),
                for (final g in _snapped)
                  Polyline(
                      points: g.path, strokeWidth: 5, color: Colors.orange),
              ]),
              MarkerLayer(markers: [
                for (final e in _insights?.events ?? const <TripEvent>[])
                  if (e.type != 'idle')
                    Marker(
                      point: LatLng(e.latitude, e.longitude),
                      width: 16,
                      height: 16,
                      child: Icon(Icons.circle,
                          size: 12,
                          color: e.type == 'speeding'
                              ? Colors.red
                              : e.type == 'harsh_braking'
                                  ? Colors.deepOrange
                                  : Colors.amber),
                    ),
                Marker(
                  point: all.first,
                  width: 28,
                  height: 28,
                  child: const Icon(Icons.trip_origin,
                      color: Colors.green, size: 22),
                ),
                Marker(
                  point: all.last,
                  width: 28,
                  height: 28,
                  child: const Icon(Icons.flag, color: Colors.red, size: 22),
                ),
                Marker(
                  point: here,
                  width: 30,
                  height: 30,
                  child: Icon(Icons.directions_car, color: primary, size: 26),
                ),
              ]),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Start',
              icon: const Icon(Icons.skip_previous),
              onPressed: () {
                _setDir(0);
                _seek(0);
              },
            ),
            IconButton(
              tooltip: 'Back 10 seconds',
              icon: const Icon(Icons.replay_10),
              onPressed: () => _seek(_now - _step),
            ),
            IconButton(
              tooltip: 'Play backwards',
              isSelected: _dir == -1,
              icon: const Icon(Icons.arrow_left),
              onPressed: () => _setDir(_dir == -1 ? 0 : -1),
            ),
            IconButton(
              tooltip: 'Pause',
              isSelected: _dir == 0,
              icon: const Icon(Icons.pause),
              onPressed: () => _setDir(0),
            ),
            IconButton(
              tooltip: 'Play',
              isSelected: _dir == 1,
              icon: const Icon(Icons.play_arrow),
              onPressed: () => _setDir(_dir == 1 ? 0 : 1),
            ),
            IconButton(
              tooltip: 'Forward 10 seconds',
              icon: const Icon(Icons.forward_10),
              onPressed: () => _seek(_now + _step),
            ),
            IconButton(
              tooltip: 'End',
              icon: const Icon(Icons.skip_next),
              onPressed: () {
                _setDir(0);
                _seek(_total);
              },
            ),
            DropdownButton<int>(
              value: _speed,
              items: [
                for (final s in _speeds)
                  DropdownMenuItem(value: s, child: Text('${s}x')),
              ],
              onChanged: (v) => setState(() => _speed = v ?? _speed),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('Follow'),
              selected: _follow,
              onSelected: (v) => setState(() => _follow = v),
            ),
          ],
        ),
        Slider(
          value: _now.clamp(0.0, _total).toDouble(),
          min: 0,
          max: _total <= 0 ? 1 : _total,
          onChanged: (v) {
            _setDir(0);
            _seek(v);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '${_clock(cur.timestamp)} · '
            '${cur.speedKmh == null ? '—' : Units.current.speed(cur.speedKmh!)} · '
            'point ${idx + 1} of ${_points.length}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const Divider(),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            itemCount: _points.length,
            itemBuilder: (context, i) {
              final p = _points[i];
              return ListTile(
                dense: true,
                selected: i == idx,
                leading: Text('${i + 1}'),
                title: Text(_clock(p.timestamp)),
                subtitle: Text(
                    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}'),
                trailing: Text(p.speedKmh == null
                    ? '—'
                    : Units.current.speed(p.speedKmh!)),
                onTap: () => _jumpToRow(i),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trip;
    return Scaffold(
      appBar: AppBar(
        title: Text('${t.startLocation} → ${t.destination}'),
        actions: [
          if (widget.shareLocked && widget.api != null)
            IconButton(
              tooltip: 'Share trip (paid package)',
              icon: const Icon(Icons.share),
              onPressed: () => showUpgradePrompt(context,
                  title: 'Trip sharing is a paid feature',
                  message:
                      'Share a live, read-only link to a trip with anyone. Upgrade your package to use it.'),
            ),
          if (widget.canShare && widget.api != null)
            IconButton(
              tooltip: 'Share trip',
              icon: const Icon(Icons.share),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ShareTripSheet(
                  tripId: t.id,
                  api: TripShareApi(MapApi(widget.api!)),
                ),
              ),
            ),
        ],
      ),
      body: _body(),
    );
  }
}
