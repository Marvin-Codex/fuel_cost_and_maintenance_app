import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../features/map/map_api.dart';
import '../features/trips/track_stats.dart';
import '../models/gps_point.dart';
import '../models/trip.dart';
import '../services/api_service.dart';
import '../services/local_gps_store.dart';

/// Replays a recorded trip: stats, the full trail, and play / pause / reverse / seek.
class TripReplayPage extends StatefulWidget {
  const TripReplayPage({
    super.key,
    required this.trip,
    required this.gpsStore,
    this.api,
  });

  final Trip trip;
  final LocalGpsStore gpsStore;

  /// Used to fetch the trail of trips recorded elsewhere (e.g. on the web).
  final ApiService? api;

  @override
  State<TripReplayPage> createState() => _TripReplayPageState();
}

class _TripReplayPageState extends State<TripReplayPage> {
  static const _speeds = [1, 5, 10, 30, 60];
  static const _step = 10000.0;

  List<GpsPoint> _points = const [];
  TrackStats _stats = TrackStats.compute(const []);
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
      : _points.last.timestamp.difference(_points.first.timestamp).inMilliseconds.toDouble();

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

  Future<void> _load() async {
    try {
      var pts = sortByTime(await widget.gpsStore.getPointsForTrip(widget.trip.id));
      if (pts.length < 2 && widget.api != null) {
        final data = await MapApi(widget.api!)
            .call('GET', '/api/v1/trips/${widget.trip.id}/track/');
        if (data is Map) pts = parseTrackPoints(data['points']);
      }
      if (!mounted) return;
      setState(() {
        _points = pts;
        _stats = TrackStats.compute(pts);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the trail. Check your connection and try again.';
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
    _seek(_points[i].timestamp.difference(_points.first.timestamp).inMilliseconds.toDouble());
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
              _stat('Distance', '${_stats.distanceKm.toStringAsFixed(2)} km'),
              _stat('Avg speed', '${_stats.avgSpeedKmh.toStringAsFixed(1)} km/h'),
              _stat('Moving avg', '${_stats.movingSpeedKmh.toStringAsFixed(1)} km/h'),
              _stat('Top speed', '${_stats.maxSpeedKmh.toStringAsFixed(1)} km/h'),
              _stat('Stopped', _dur(_stats.stopped)),
              _stat('Points', '${_stats.pointCount}'),
            ]),
          ),
        ),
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
              ]),
              MarkerLayer(markers: [
                Marker(
                  point: all.first,
                  width: 28,
                  height: 28,
                  child: const Icon(Icons.trip_origin, color: Colors.green, size: 22),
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
            '${cur.speedKmh == null ? '—' : '${cur.speedKmh!.toStringAsFixed(0)} km/h'} · '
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
                    : '${p.speedKmh!.toStringAsFixed(0)} km/h'),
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
      appBar: AppBar(title: Text('${t.startLocation} → ${t.destination}')),
      body: _body(),
    );
  }
}
