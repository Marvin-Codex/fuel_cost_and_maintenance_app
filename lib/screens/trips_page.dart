import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/trip.dart';
import '../models/vehicle.dart';
import '../services/access.dart';
import '../services/local_trip_store.dart';

class TripsPage extends StatefulWidget {
  const TripsPage({
    super.key,
    required this.store,
    required this.vehicles,
    this.selectedVehicleId,
    required this.access,
    required this.onChanged,
  });

  final LocalTripStore store;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final Access access;
  final VoidCallback onChanged;

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  bool _tracking = false;
  bool _saving = false;
  String? _error;
  final List<Position> _points = [];
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  DateTime? _startedAt;
  String? _activeVehicleId;
  StreamSubscription<Position>? _subscription;
  Timer? _elapsedTimer;
  Position? _currentPosition;
  double _distanceMeters = 0;
  double _speedKmh = 0;
  bool _mapReady = false;
  final MapController _mapController = MapController();
  String _historyRange = '30';

  @override
  void dispose() {
    _subscription?.cancel();
    _elapsedTimer?.cancel();
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!widget.access.canRecordTrip) {
      setState(() => _error = 'Your role cannot record trips.');
      return;
    }
    if (widget.vehicles.isEmpty) {
      setState(() => _error = 'Add a vehicle before recording a trip.');
      return;
    }
    final selectedVehicles = widget.vehicles
        .where((vehicle) => vehicle.id == widget.selectedVehicleId);
    _activeVehicleId = selectedVehicles.isEmpty
        ? widget.vehicles.first.id
        : selectedVehicles.first.id;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _error = 'Turn on location services to record a trip.');
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(
          () => _error = 'Location permission is required to record a trip.',
        );
        return;
      }
      _points.clear();
      _originController.clear();
      _destinationController.clear();
      _currentPosition = null;
      _distanceMeters = 0;
      _speedKmh = 0;
      _mapReady = false;
      _startedAt = DateTime.now();
      setState(() {
        _tracking = true;
        _error = null;
      });
      _elapsedTimer?.cancel();
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      _subscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 3,
        ),
      ).listen((position) {
        if (!mounted) return;
        setState(() {
          _currentPosition = position;
          _speedKmh = position.speed.isFinite && position.speed > 0
              ? position.speed * 3.6
              : 0;
          if (_points.isEmpty) {
            _points.add(position);
            _originController.text = _formatCoordinates(position);
          } else {
            final previous = _points.last;
            final segmentMeters = Geolocator.distanceBetween(
              previous.latitude,
              previous.longitude,
              position.latitude,
              position.longitude,
            );
            if (segmentMeters >= 3) {
              _distanceMeters += segmentMeters;
              _points.add(position);
            }
          }
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _mapReady && _tracking) {
            _mapController.move(
              LatLng(position.latitude, position.longitude),
              15,
            );
          }
        });
      }, onError: (Object error) {
        if (!mounted) return;
        _elapsedTimer?.cancel();
        setState(() {
          _tracking = false;
          _error = 'Location tracking stopped: $error';
        });
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start tracking: $e');
    }
  }

  Future<void> _stop() async {
    if (_saving) return;
    await _subscription?.cancel();
    _subscription = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    final current = _currentPosition;
    if (current != null) {
      if (_points.isEmpty) {
        _points.add(current);
      } else {
        final previous = _points.last;
        final segmentMeters = Geolocator.distanceBetween(
          previous.latitude,
          previous.longitude,
          current.latitude,
          current.longitude,
        );
        if (segmentMeters > 1) {
          _distanceMeters += segmentMeters;
          _points.add(current);
        }
      }
    }
    if (_points.length < 2 || _distanceMeters < 10 || _startedAt == null) {
      setState(() {
        _tracking = false;
        _error =
            'Not enough movement recorded to save this trip. Travel at least 10 m before stopping.';
      });
      return;
    }
    final trip = Trip(
      id: 'trip-${DateTime.now().millisecondsSinceEpoch}',
      vehicleId: _activeVehicleId ?? widget.vehicles.first.id,
      startLocation: _originController.text.trim().isEmpty
          ? _formatCoordinates(_points.first)
          : _originController.text.trim(),
      destination: _destinationController.text.trim().isEmpty
          ? _formatCoordinates(_points.last)
          : _destinationController.text.trim(),
      startedAt: _startedAt!,
      endedAt: DateTime.now(),
      distanceKm: _distanceMeters / 1000.0,
      notes: '${_points.length} GPS points recorded.',
    );
    setState(() => _saving = true);
    try {
      await widget.store.addTrip(trip);
      widget.onChanged();
      if (!mounted) return;
      setState(() {
        _tracking = false;
        _points.clear();
        _currentPosition = null;
        _startedAt = null;
        _activeVehicleId = null;
        _distanceMeters = 0;
        _speedKmh = 0;
        _originController.clear();
        _destinationController.clear();
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trip saved to your history.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _tracking = false;
          _error = 'Could not save trip locally: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatCoordinates(Position position) =>
      '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds < 0 ? 0 : seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final remainingSeconds = duration.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${remainingSeconds}s';
    return '${remainingSeconds}s';
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  Future<void> _showTripDetails(Trip trip) async {
    final duration = trip.durationSeconds;
    final averageSpeed = trip.averageSpeedKmh;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Trip details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${trip.startLocation} → ${trip.destination}'),
              const SizedBox(height: 16),
              _TripDetailRow(
                  label: 'Started', value: _formatDateTime(trip.startedAt)),
              _TripDetailRow(
                  label: 'Ended', value: _formatDateTime(trip.endedAt)),
              _TripDetailRow(
                  label: 'Duration', value: _formatDuration(duration)),
              _TripDetailRow(
                label: 'Distance',
                value: '${trip.distanceKm.toStringAsFixed(2)} km',
              ),
              _TripDetailRow(
                label: 'Average speed',
                value: averageSpeed == null
                    ? '—'
                    : '${averageSpeed.toStringAsFixed(1)} km/h',
              ),
              if (trip.notes.isNotEmpty)
                _TripDetailRow(label: 'Notes', value: trip.notes),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allTrips = widget.store.trips.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final days = int.tryParse(_historyRange);
    final cutoff =
        days == null ? null : DateTime.now().subtract(Duration(days: days));
    final trips = cutoff == null
        ? allTrips
        : allTrips.where((trip) => !trip.startedAt.isBefore(cutoff)).toList();
    final elapsedSeconds = _startedAt == null
        ? 0
        : DateTime.now().difference(_startedAt!).inSeconds;
    final currentPoint = _currentPosition;
    final mapCenter = currentPoint == null
        ? const LatLng(0.3476, 32.5825)
        : LatLng(currentPoint.latitude, currentPoint.longitude);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Trips',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text('Record journeys with GPS and review history.'),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 8),
        ],
        if (_tracking) ...[
          Text('Trip in progress',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SizedBox(
            height: 280,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: mapCenter,
                  initialZoom: 15,
                  onMapReady: () {
                    _mapReady = true;
                    if (currentPoint != null) {
                      _mapController.move(mapCenter, 15);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'fuel_cost_and_maintenance_app',
                  ),
                  if (_points.isNotEmpty)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _points
                              .map((point) =>
                                  LatLng(point.latitude, point.longitude))
                              .toList(),
                          strokeWidth: 5,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                  if (_points.isNotEmpty || currentPoint != null)
                    MarkerLayer(
                      markers: [
                        if (_points.isNotEmpty)
                          Marker(
                            point: LatLng(
                              _points.first.latitude,
                              _points.first.longitude,
                            ),
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.trip_origin,
                              color: Colors.green,
                              size: 28,
                            ),
                          ),
                        if (currentPoint != null)
                          Marker(
                            point: mapCenter,
                            width: 44,
                            height: 44,
                            child: const Icon(
                              Icons.my_location,
                              color: Colors.red,
                              size: 30,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _LiveMetric(
                  label: 'Distance',
                  value: '${(_distanceMeters / 1000).toStringAsFixed(2)} km'),
              _LiveMetric(
                  label: 'Duration', value: _formatDuration(elapsedSeconds)),
              _LiveMetric(
                  label: 'Speed',
                  value: '${_speedKmh.toStringAsFixed(0)} km/h'),
              _LiveMetric(label: 'GPS fixes', value: '${_points.length}'),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _originController,
            decoration: const InputDecoration(
              labelText: 'Origin (editable)',
              prefixIcon: Icon(Icons.trip_origin),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _destinationController,
            decoration: const InputDecoration(
              labelText: 'Destination (blank uses stop location)',
              prefixIcon: Icon(Icons.flag_outlined),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            currentPoint == null
                ? 'Locating current position…'
                : 'Current location: ${_formatCoordinates(currentPoint)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        FilledButton.icon(
          onPressed: _saving
              ? null
              : _tracking
                  ? _stop
                  : (_points.length >= 2 ? _stop : _start),
          icon: Icon(_saving
              ? Icons.hourglass_top
              : _tracking
                  ? Icons.stop
                  : Icons.play_arrow),
          label: Text(_saving
              ? 'Saving trip…'
              : _tracking
                  ? 'Stop trip and save'
                  : _points.length >= 2
                      ? 'Save trip'
                      : 'Start trip'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('History',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            DropdownButton<String>(
              value: _historyRange,
              onChanged: (value) {
                if (value != null) setState(() => _historyRange = value);
              },
              items: const [
                DropdownMenuItem(value: '7', child: Text('Last 7 days')),
                DropdownMenuItem(value: '30', child: Text('Last 30 days')),
                DropdownMenuItem(value: '60', child: Text('Last 60 days')),
                DropdownMenuItem(value: 'all', child: Text('All time')),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (trips.isEmpty)
          Text(cutoff == null
              ? 'No trips recorded yet.'
              : 'No trips in this period.')
        else
          for (final trip in trips)
            Card(
              child: ListTile(
                leading: const Icon(Icons.alt_route),
                title: Text('${trip.startLocation} → ${trip.destination}'),
                subtitle: Text(
                  '${_formatDateTime(trip.startedAt)} · '
                  '${trip.distanceKm.toStringAsFixed(2)} km · '
                  '${_formatDuration(trip.durationSeconds)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showTripDetails(trip),
              ),
            ),
      ],
    );
  }
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 120),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
}

class _TripDetailRow extends StatelessWidget {
  const _TripDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}
