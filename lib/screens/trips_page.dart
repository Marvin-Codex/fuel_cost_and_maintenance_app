import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../services/gps_noise_filter.dart';
import '../services/place_namer.dart';
import '../services/gps_service.dart';
import '../core/app_theme.dart';
import '../features/map/danger_zones.dart';
import '../services/danger_alerts.dart';
import '../features/map/map_api.dart';
import '../features/map/map_cache.dart';
import '../features/tracking/tracker_api.dart';
import '../features/tracking/tracker_models.dart';
import '../features/tracking/tracker_position_source.dart';
import '../models/gps_point.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import '../services/access.dart';
import '../services/api_service.dart';
import '../services/local_gps_store.dart';
import '../services/local_trip_store.dart';
import '../features/trips/driving_insights.dart';
import '../widgets/insights_summary.dart';
import '../services/local_vehicle_store.dart';
import '../widgets/odometer_prompt.dart';
import '../widgets/odometer_trip_card.dart';
import '../widgets/pull_to_refresh.dart';
import 'trip_replay_page.dart';
import '../services/units.dart';
import '../services/local_fuel_store.dart';
import '../services/trip_fuel_links.dart';
import '../widgets/trip_refill_dialog.dart';

class TripsPage extends StatefulWidget {
  const TripsPage({
    super.key,
    required this.store,
    required this.gpsStore,
    required this.vehicles,
    this.selectedVehicleId,
    required this.access,
    required this.onChanged,
    this.fuelStore,
    this.priceFor,
    this.api,
    this.vehicleStore,
    this.mapCache,
  });

  /// Offline copy of danger zones for alerts without a connection.
  final MapCache? mapCache;

  /// When given, a vehicle with a live GPS tracker records trips from the tracker, not the phone.
  final ApiService? api;

  /// Keeps the vehicle odometer moving and offers the optional odometer check around trips.
  final LocalVehicleStore? vehicleStore;
  final LocalTripStore store;
  final LocalGpsStore gpsStore;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final Access access;
  final VoidCallback onChanged;
  final LocalFuelStore? fuelStore;
  final double Function(Vehicle vehicle)? priceFor;

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  String _historyVehicle = 'all';
  bool _tracking = false;
  bool _usingTracker = false;
  bool _saving = false;
  String? _error;
  final List<Position> _points = [];
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  DateTime? _startedAt;
  String? _activeVehicleId;
  bool _unknownPick = false;

  bool get _unknown => _unknownPick || widget.vehicles.isEmpty;
  bool get _canRecord =>
      widget.access.canRecordTrip &&
      (_unknown ? widget.access.canRecordUnknownVehicle : widget.vehicles.isNotEmpty);
  StreamSubscription<Position>? _subscription;
  Timer? _elapsedTimer;
  Position? _currentPosition;
  double _distanceMeters = 0;
  double _speedKmh = 0;
  final MapController _mapController = MapController();
  bool _mapReady = false;
  LatLng? _lastFix; // phone position before/between trips, so the map opens where you are

  @override
  void initState() {
    super.initState();
    unawaited(_locateIdle());
  }

  /// Finds the phone's position so the live-trip map opens on it (not a default city).
  Future<void> _locateIdle() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) return;
      final cached = await Geolocator.getLastKnownPosition();
      if (cached != null) _setFix(LatLng(cached.latitude, cached.longitude));
      final fresh = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      _setFix(LatLng(fresh.latitude, fresh.longitude));
    } catch (_) {
      // Keep whatever we have; the live stream corrects it once a trip starts.
    }
  }

  void _setFix(LatLng fix) {
    if (!mounted) return;
    setState(() => _lastFix = fix);
    if (_mapReady && _currentPosition == null) {
      try {
        _mapController.move(fix, 16);
      } catch (_) {/* map not attached (tab switched); onMapReady recentres */}
    }
  }
  bool _followMe = true; // camera follows the vehicle until the person pans the map
  String _historyRange = 'all';

  final Set<String> _localTripIds = {};

  // Danger-zone alerts while recording: zones are refreshed every few minutes or kilometres.
  DangerZones _zones = DangerZones.empty;
  LatLng? _zonesAt;
  DateTime _zonesAtTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _zonesLoading = false;
  final Set<String> _warnedZones = {};

  void _checkDangerZones(LatLng here) {
    final api = widget.api;
    if (api == null) return;
    final stale = DateTime.now().difference(_zonesAtTime).inMinutes >= 5 ||
        (_zonesAt != null &&
            const Distance().as(LengthUnit.Meter, _zonesAt!, here) > 4000);
    if (stale && !_zonesLoading) {
      _zonesLoading = true;
      DangerZones.load(MapApi(api, cache: widget.mapCache), [here], radiusM: 8000).then((z) {
        _zones = z;
        _zonesAt = here;
        _zonesAtTime = DateTime.now();
        _zonesLoading = false;
      });
    }
    for (final z in _zones.containing(here)) {
      if (!_warnedZones.add(z.id) || !mounted) continue;
      HapticFeedback.heavyImpact();
      unawaited(DangerAlerts.notify('Danger zone ahead',
          'Reported ${z.info.label.toLowerCase()} nearby. Stay alert.'));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 8),
          backgroundColor: z.info.color,
          content: Text(
              'Reported ${z.info.label.toLowerCase()} nearby. Stay alert and keep your doors locked.'),
        ));
    }
  }

  // Refills logged for the trip being recorded (the trip's client id is fixed when it starts).
  String? _tripClientId;
  // The reading confirmed when this trip started; refills logged for the trip reuse it.
  int? _startOdometerKm;
  double _loggedLitres = 0;

  // In-memory buffer of GpsPoints captured during this session
  final List<GpsPoint> _gpsPoints = [];
  int? _currentOdometer;

  DateTime _lastPointTime = DateTime.fromMillisecondsSinceEpoch(0);
  LatLng? _lastPoint;

  /// Throws away bad GPS fixes (wrong first fix, jumps, drift while parked) before they are
  /// recorded as movement. Only used for the phone's GPS; a tracker's data is taken as is.
  final GpsNoiseFilter _noise = GpsNoiseFilter();

  @override
  void dispose() {
    _tabs.dispose();
    _subscription?.cancel();
    _elapsedTimer?.cancel();
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  /// Which vehicle the next trip is for: the active one, or one that is not stored.
  Widget _vehicleModeBar() {
    if (widget.vehicles.isEmpty || !widget.access.canRecordUnknownVehicle) {
      return const SizedBox.shrink();
    }
    final selected = widget.vehicles.firstWhere(
      (v) => v.id == widget.selectedVehicleId,
      orElse: () => widget.vehicles.first,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.directions_car_outlined),
            label: Text(selected.label, overflow: TextOverflow.ellipsis),
          ),
          const ButtonSegment(
            value: true,
            icon: Icon(Icons.help_outline),
            label: Text('Other / unknown'),
          ),
        ],
        selected: {_unknownPick},
        onSelectionChanged: _tracking
            ? null
            : (v) => setState(() => _unknownPick = v.first),
      ),
    );
  }

  Future<int?> _askOdometer(OdometerMoment moment) async {
    final store = widget.vehicleStore;
    final id = _activeVehicleId;
    if (store == null || id == null || id == unknownVehicleId) return null;
    final vehicle = widget.vehicles.firstWhere((v) => v.id == id,
        orElse: () => widget.vehicles.first);
    try {
      return await askOdometer(context,
          store: store,
          vehicleId: id,
          vehicleLabel: vehicle.label,
          moment: moment);
    } catch (_) {
      // The check is optional: never let it get in the way of a trip.
    }
    return null;
  }

  Vehicle? get _recordingVehicle {
    final id = _activeVehicleId;
    if (id == null) return null;
    for (final v in widget.vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// Optional refill prompt before a trip (beforeTrip) or while it is being recorded.
  Future<void> _refillPrompt({required bool beforeTrip}) async {
    final fuelStore = widget.fuelStore;
    final vehicleStore = widget.vehicleStore;
    final vehicle = _recordingVehicle;
    final clientId = _tripClientId;
    if (fuelStore == null || vehicleStore == null || vehicle == null || clientId == null) return;
    if (!widget.access.can(Permission.fuelAdd)) return;
    try {
      if (beforeTrip && (await vehicleStore.setting('ask_refill')) == 'off') return;
      if (!mounted) return;
      final id = await showTripRefillDialog(
        context,
        beforeTrip: beforeTrip,
        vehicleId: vehicle.id,
        vehicleLabel: vehicle.label,
        fuelStore: fuelStore,
        links: TripFuelLinks(vehicleStore),
        tripClientId: clientId,
        pricePerLitre: widget.priceFor?.call(vehicle) ?? 0,
        setAsk: (ask) => vehicleStore.putSetting('ask_refill', ask ? 'on' : 'off'),
        knownOdometerKm: beforeTrip ? _startOdometerKm : null,
        suggestedOdometerKm: beforeTrip
            ? null
            : (_currentOdometer == null
                ? null
                : _currentOdometer! + (_distanceMeters / 1000).round()),
      );
      if (id != null) await _recountLoggedFuel();
    } catch (_) {
      // Optional: never let it get in the way of a trip.
    }
  }

  Future<void> _recountLoggedFuel() async {
    final store = widget.fuelStore;
    final vehicleStore = widget.vehicleStore;
    final clientId = _tripClientId;
    if (store == null || vehicleStore == null || clientId == null) return;
    final ids = await TripFuelLinks(vehicleStore).fuelIdsFor(clientId);
    final records = await store.recordsAsync;
    final litres = records.where((r) => ids.contains(r.id)).fold<double>(0, (a, r) => a + r.litres);
    if (mounted) setState(() => _loggedLitres = litres);
  }

  Future<void> _start() async {
    if (!widget.access.canRecordTrip) {
      setState(() => _error = 'Your role cannot record trips.');
      return;
    }
    if (!_canRecord) {
      setState(() => _error = _unknown
          ? 'Add a vehicle, or ask for permission to record trips without one.'
          : 'Add a vehicle before recording a trip.');
      return;
    }
    final selectedVehicles = widget.vehicles
        .where((vehicle) => vehicle.id == widget.selectedVehicleId);
    _activeVehicleId = _unknown
        ? unknownVehicleId
        : selectedVehicles.isEmpty
            ? widget.vehicles.first.id
            : selectedVehicles.first.id;
    try {
      // A vehicle with a live tracker records from the tracker: better data, and no phone
      // location permission is needed.
      final tracker = _unknown ? null : await _liveTrackerFor(_activeVehicleId!);
      if (tracker == null) {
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
            () => _error =
                'Location permission is required to record a trip.',
          );
          return;
        }
      }
      _startOdometerKm = await _askOdometer(OdometerMoment.start);
      if (!mounted) return;
      _tripClientId = 'trip-${DateTime.now().millisecondsSinceEpoch}';
      _loggedLitres = 0;
      await _refillPrompt(beforeTrip: true);
      if (!mounted) return;
      // Clear state
      _noise.reset();
      _lastPoint = null;
      _lastPointTime = DateTime.fromMillisecondsSinceEpoch(0);
      _points.clear();
      _gpsPoints.clear(); // Clear local GpsPoint objects
      _originController.clear();
      _destinationController.clear();
      _currentPosition = null;
      _distanceMeters = 0;
      _speedKmh = 0;
      _startedAt = DateTime.now();
      _localTripIds.clear();
      setState(() {
        _tracking = true;
        _warnedZones.clear();
        _usingTracker = tracker != null;
        _error = null;
      });
      _elapsedTimer?.cancel();
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      if (tracker != null) {
        _subscription = TrackerPositionSource(
          TrackerApi(MapApi(widget.api!)),
          _activeVehicleId!,
          since: _startedAt!,
        ).stream.listen(_handlePosition);
        return;
      }
      _followMe = true;
      _listenToPhoneGps();
      unawaited(_centerOnMe());
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start tracking: $e');
    }
  }

  /// Fixes the map on the vehicle right away instead of waiting for the first stream update.
  Future<void> _centerOnMe() async {
    try {
      final first = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
          );
      if (!mounted || !_tracking) return;
      if (_currentPosition == null) setState(() => _currentPosition = first);
      if (_mapReady) {
        try {
          _mapController.move(LatLng(first.latitude, first.longitude), 16);
        } catch (_) {}
      }
      // A cached position can be hours old and far away. Only a fresh one may start the trail;
      // otherwise it just centres the map and the stream supplies the real start.
      if (DateTime.now().difference(first.timestamp).inSeconds.abs() <= 10) _handlePosition(first);
    } catch (_) {
      // The stream will deliver the first position shortly.
    }
  }

  /// Phone GPS stream (high accuracy, background-safe). If the platform drops the stream the
  /// trip is NOT ended: the subscription is re-opened after a short pause so the trail goes on.
  void _listenToPhoneGps() {
    _subscription?.cancel();
    _subscription = Geolocator.getPositionStream(
      locationSettings: GpsService.tripSettings(),
    ).listen(_handlePosition, onError: (Object error) {
      if (!mounted || !_tracking) return;
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted && _tracking && !_usingTracker) _listenToPhoneGps();
      });
    }, onDone: () {
      if (!mounted || !_tracking || _usingTracker) return;
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted && _tracking && !_usingTracker) _listenToPhoneGps();
      });
    });
  }

  /// The vehicle's tracker if it has reported in the last few minutes, otherwise null (phone GPS).
  Future<Tracker?> _liveTrackerFor(String vehicleId) async {
    final api = widget.api;
    if (api == null) return null;
    try {
      final fleet = await TrackerApi(MapApi(api)).fleet();
      return fleet
          .where((t) => t.vehicleId == vehicleId && t.state != TrackerState.offline)
          .firstOrNull;
    } catch (_) {
      return null; // no connection or no access: fall back to the phone
    }
  }

  void _handlePosition(Position position) {
    if (!mounted) return;

    // A tracker's own timestamp is the truth; the phone's callback time is close enough.
    final now = _usingTracker ? position.timestamp : DateTime.now();
    final point = LatLng(position.latitude, position.longitude);
    if (_tracking) _checkDangerZones(point);

    if (!_usingTracker && _tracking) {
      final verdict = _noise.add(GpsFix(
        point: point,
        time: position.timestamp,
        accuracyM: position.accuracy,
        speedMps: position.speed,
      ));
      if (verdict != GpsVerdict.accept) {
        // Keep the live speed readout honest while parked, but record nothing.
        if (verdict == GpsVerdict.drift && mounted) setState(() => _speedKmh = 0);
        return;
      }
    }

    // "Whichever first" filter: emit if 5s OR 10m since last point
    final timeDelta = now.difference(_lastPointTime).inSeconds;
    final distanceDelta = _lastPoint == null
        ? double.infinity
        : Geolocator.distanceBetween(
            _lastPoint!.latitude,
            _lastPoint!.longitude,
            point.latitude,
            point.longitude,
          );

    final shouldEmit = timeDelta >= 5 || distanceDelta >= 10;

    if (shouldEmit) {
      setState(() {
        _currentPosition = position;
        _speedKmh = position.speed.isFinite && position.speed > 0
            ? position.speed * 3.6
            : 0;

        if (_points.isEmpty || _points.last != position) {
          _points.add(position);
          if (_originController.text.isEmpty) {
            final plain = PlaceNamer.coords(point.latitude, point.longitude);
            _originController.text = plain;
            // Upgrade to a place name when online; never overwrite something the person typed.
            PlaceNamer.label(point.latitude, point.longitude).then((named) {
              if (mounted && _originController.text == plain) {
                _originController.text = named;
              }
            });
          }
        }

        // Create GpsPoint for storage
        final gpsPoint = GpsPoint(
          latitude: point.latitude,
          longitude: point.longitude,
          altitude: position.altitude,
          speedKmh: position.speed.isFinite ? position.speed * 3.6 : null,
          heading: position.heading,
          odometer: _currentOdometer,
          timestamp: now,
        );
        _gpsPoints.add(gpsPoint);
        _lastPointTime = now;
        _lastPoint = point;
      });
      if (_mapReady && _followMe) {
        _mapController.move(point, _mapController.camera.zoom < 15 ? 16 : _mapController.camera.zoom);
      }
    }
  }

  Future<void> _stop() async {
    if (_saving) return;
    await _subscription?.cancel();
    _subscription = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;

    // Add final position if available
    final current = _currentPosition;
    if (current != null && _startedAt != null && _gpsPoints.isNotEmpty) {
      if (_points.isEmpty || _points.last != current) {
        _points.add(current);
        // Also add to GPS points for storage
        if (_gpsPoints.isEmpty || _gpsPoints.last.latitude != current.latitude) {
          final gpsPoint = GpsPoint(
            latitude: current.latitude,
            longitude: current.longitude,
            altitude: current.altitude,
            speedKmh: current.speed.isFinite ? current.speed * 3.6 : null,
            heading: current.heading,
            odometer: _currentOdometer,
            timestamp: DateTime.now(),
          );
          _gpsPoints.add(gpsPoint);
        }
      }
    }

    // Calculate distance from GPS points
    if (_gpsPoints.length >= 2) {
      for (int i = 1; i < _gpsPoints.length; i++) {
        _distanceMeters += Geolocator.distanceBetween(
          _gpsPoints[i - 1].latitude,
          _gpsPoints[i - 1].longitude,
          _gpsPoints[i].latitude,
          _gpsPoints[i].longitude,
        );
      }
    }

    if (_gpsPoints.length < 2 || _distanceMeters < 10 || _startedAt == null) {
      setState(() {
        _tracking = false;
        _usingTracker = false;
        _error =
            'Not enough movement recorded to save this trip. Travel at least 10 m before stopping.';
      });
      return;
    }

    // Name the start (if it is still bare coordinates, e.g. offline at the start) and the end.
    final firstPt = _gpsPoints.first;
    final lastPt = _gpsPoints.last;
    final startPlain = PlaceNamer.coords(firstPt.latitude, firstPt.longitude);
    final startText = _originController.text.trim();
    final startName = (startText.isEmpty || startText == startPlain)
        ? await PlaceNamer.label(firstPt.latitude, firstPt.longitude)
        : startText;
    final destText = _destinationController.text.trim();
    final destName = destText.isEmpty
        ? await PlaceNamer.label(lastPt.latitude, lastPt.longitude)
        : destText;

    final trip = Trip(
      id: 'trip-${DateTime.now().millisecondsSinceEpoch}',
      vehicleId: _activeVehicleId ?? unknownVehicleId,
      startLocation: startName,
      destination: destName,
      startedAt: _startedAt!,
      endedAt: DateTime.now(),
      distanceKm: _distanceMeters / 1000.0,
      startOdometerKm: _currentOdometer,
      endOdometerKm: _currentOdometer != null
          ? _currentOdometer! + (_distanceMeters / 1000).round()
          : null,
      notes: _usingTracker
          ? '${_gpsPoints.length} points recorded by the vehicle tracker.'
          : '${_gpsPoints.length} GPS points recorded.',
      clientId: _tripClientId ?? 'trip-${DateTime.now().millisecondsSinceEpoch}',
    );

    setState(() => _saving = true);

    try {
      // Save trip locally
      await widget.store.addTrip(trip);

      // Save GPS points locally
      final tripId = trip.id;
      await widget.gpsStore.addPointsBatch(
        tripId: tripId,
        vehicleId: _activeVehicleId ?? unknownVehicleId,
        points: _gpsPoints,
      );

      // Keep the odometer moving by this trip's distance, then offer the optional reading, which
      // recalibrates that estimate.
      final vehicleStore = widget.vehicleStore;
      if (vehicleStore != null && trip.vehicleId != unknownVehicleId) {
        await vehicleStore.addEstimatedDistance(
            trip.vehicleId, trip.distanceKm);
        if (mounted) await _askOdometer(OdometerMoment.end);
      }

      widget.onChanged();

      if (!mounted) return;
      setState(() {
        _tracking = false;
        _usingTracker = false;
        _points.clear();
        _gpsPoints.clear();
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
        const SnackBar(content: Text('Trip saved with GPS points.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _tracking = false;
          _usingTracker = false;
        _usingTracker = false;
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
    final points = await widget.gpsStore.getPointsForTrip(trip.id);
    final hasTracks = points.length >= 2;

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Trip details'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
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
                    label: 'Duration',
                    value: _formatDuration(trip.durationSeconds)),
                _TripDetailRow(
                  label: 'Distance',
                  value: Units.current.distance(trip.distanceKm, digits: 2),
                ),
                _TripDetailRow(
                  label: 'Average speed',
                  value: trip.averageSpeedKmh == null
                      ? '—'
                      : Units.current.speed(trip.averageSpeedKmh!, digits: 1),
                ),
                if (trip.estFuelUsedLiters != null) ...[
                  _TripDetailRow(
                      label: 'Est. fuel used',
                      value: Units.current.volume(trip.estFuelUsedLiters!, digits: 2)),
                  if (trip.estFuelCost != null)
                    _TripDetailRow(
                        label: 'Est. fuel cost',
                        value: trip.estFuelCost!.toStringAsFixed(0)),
                  if (trip.estTankStartLiters != null && trip.estTankEndLiters != null)
                    _TripDetailRow(
                        label: 'Tank start → end',
                        value:
                            '${Units.current.volume(trip.estTankStartLiters!)} → ${Units.current.volume(trip.estTankEndLiters!)}'),
                  if (trip.estBasis != null)
                    _TripDetailRow(label: 'Estimate basis', value: trip.estBasis!),
                ],
                if (hasTracks)
                  Text(
                    'GPS: ${points.length} points recorded',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (trip.notes.isNotEmpty)
                  _TripDetailRow(label: 'Notes', value: trip.notes),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(this.context).push(MaterialPageRoute<void>(
                builder: (_) => TripReplayPage(
                  trip: trip,
                  gpsStore: widget.gpsStore,
                  api: widget.api,
                  canShare: widget.access.can(Permission.tripsShare),
                  shareLocked: widget.access.can(Permission.tripsEdit) &&
                      !widget.access.can(Permission.tripsShare),
                ),
              ));
            },
            icon: const Icon(Icons.play_circle),
            label: const Text('View trail'),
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
    final known = widget.vehicles.map((v) => v.id).toSet();
    final historyVehicle = _historyVehicle == 'all' ||
            _historyVehicle == unknownVehicleId ||
            known.contains(_historyVehicle)
        ? _historyVehicle
        : 'all';
    final trips = allTrips
        .where((trip) =>
            (cutoff == null || !trip.startedAt.isBefore(cutoff)) &&
            (historyVehicle == 'all' || trip.vehicleId == historyVehicle))
        .toList();
    final elapsedSeconds = _startedAt == null
        ? 0
        : DateTime.now().difference(_startedAt!).inSeconds;
    final currentPoint = _currentPosition;
    final mapCenter = currentPoint != null
        ? LatLng(currentPoint.latitude, currentPoint.longitude)
        : (_lastFix ?? const LatLng(0.3476, 32.5825));

    // Build the trip history list
    Widget buildHistoryList() {
      if (trips.isEmpty) {
        return EmptyListState(
          icon: Icons.alt_route,
          title: (cutoff == null && historyVehicle == 'all') ? 'No trips recorded yet' : 'No trips in this period',
          message: (cutoff == null && historyVehicle == 'all')
              ? 'Start recording trips to build your travel history.'
              : 'Try a different vehicle or time range, or record a new trip.',
          onRefresh: null,
        );
      }

      return Column(
        children: [
          for (final trip in trips)
            Card(
              child: ListTile(
                leading: const Icon(Icons.alt_route),
                title: Text('${trip.startLocation} → ${trip.destination}'),
                subtitle: Text(
                  '${_formatDateTime(trip.startedAt)} · '
                  '${Units.current.distance(trip.distanceKm, digits: 2)} · '
                  '${_formatDuration(trip.durationSeconds)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showTripDetails(trip),
              ),
            ),
        ],
      );
    }

    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: [
            Tab(
              icon: Icon(_tracking ? Icons.fiber_manual_record : Icons.sensors,
                  color: _tracking ? Colors.red : null),
              text: _tracking ? 'Live • recording' : 'Live trip',
            ),
            const Tab(icon: Icon(Icons.speed_outlined), text: 'No GPS'),
            const Tab(icon: Icon(Icons.history), text: 'History'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              PullToRefresh(
                  onRefresh: () async => widget.onChanged(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
          _vehicleModeBar(),
          SectionHeader('Live Trip', action: TextButton(
            onPressed: _tracking ? _stop : _start,
            child: Text(_tracking ? 'Stop trip' : 'Start trip'),
          )),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 8),
          ],
          if (_tracking) ...[
            Text('Trip in progress',
                style: Theme.of(context).textTheme.titleLarge),
            if (_usingTracker)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Icon(Icons.satellite_alt_rounded,
                      size: 16, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 6),
                  const Expanded(
                      child: Text('Using the vehicle tracker. Positions arrive every few seconds.')),
                ]),
              ),
            if (widget.fuelStore != null && widget.access.can(Permission.fuelAdd))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  OutlinedButton.icon(
                    onPressed: () => _refillPrompt(beforeTrip: false),
                    icon: const Icon(Icons.local_gas_station),
                    label: const Text('Log fuel'),
                  ),
                  if (_loggedLitres > 0) ...[
                    const SizedBox(width: 12),
                    Text('${Units.current.volume(_loggedLitres)} logged'),
                  ],
                ]),
              ),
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
                      if (currentPoint != null || _lastFix != null) {
                        _mapController.move(mapCenter, 16);
                      }
                    },
                    onPositionChanged: (_, hasGesture) {
                      if (hasGesture && _followMe) setState(() => _followMe = false);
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
            if (!_followMe)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => _followMe = true);
                    final p = _currentPosition;
                    if (p != null && _mapReady) {
                      _mapController.move(LatLng(p.latitude, p.longitude), 16);
                    }
                  },
                  icon: const Icon(Icons.my_location, size: 18),
                  label: const Text('Follow my location'),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _LiveMetric(
                    label: 'Distance',
                    value: Units.current.distance(_distanceMeters / 1000, digits: 2)),
                _LiveMetric(
                    label: 'Duration', value: _formatDuration(elapsedSeconds)),
                _LiveMetric(
                    label: 'Speed',
                    value: Units.current.speed(_speedKmh)),
                _LiveMetric(label: 'GPS fixes', value: '${_points.length}'),
              ],
            ),
            if (_tracking && _gpsPoints.length >= 2) ...[
              const SizedBox(height: 12),
              InsightsSummary(
                insights: computeInsights(
                    _gpsPoints.map(Fix.fromGps).toList(),
                    distanceKm: _distanceMeters / 1000),
                asOf: _gpsPoints.last.timestamp,
              ),
            ],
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
                    ],
                  ),
                ),
              PullToRefresh(
                  onRefresh: () async => widget.onChanged(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
          _vehicleModeBar(),
          if (_canRecord)
            Builder(builder: (context) {
              if (_unknown) {
                return OdometerTripCard(
                  store: widget.store,
                  vehicleId: unknownVehicleId,
                  vehicleLabel: 'Other vehicle',
                  enabled: !_tracking,
                  vehicleStore: null, // nothing here may touch a stored vehicle's odometer
                  onChanged: widget.onChanged,
                );
              }
              final vehicle = widget.vehicles.firstWhere(
                (v) => v.id == widget.selectedVehicleId,
                orElse: () => widget.vehicles.first,
              );
              return OdometerTripCard(
                store: widget.store,
                vehicleId: vehicle.id,
                vehicleLabel: vehicle.label,
                enabled: !_tracking,
                vehicleStore: widget.vehicleStore,
                onChanged: widget.onChanged,
              );
            }),
          if (!_canRecord)
            const EmptyState(
              icon: Icons.speed_outlined,
              title: 'Not available',
              message: 'Trips by odometer need a vehicle and permission to record trips.',
            ),
                    ],
                  ),
                ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: historyVehicle,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle',
                    prefixIcon: Icon(Icons.directions_car_outlined),
                  ),
                  onChanged: (value) {
                    if (value != null) setState(() => _historyVehicle = value);
                  },
                  items: [
                    const DropdownMenuItem(
                        value: 'all', child: Text('All vehicles')),
                    for (final v in widget.vehicles)
                      DropdownMenuItem(
                        value: v.id,
                        child: Text(v.label, overflow: TextOverflow.ellipsis),
                      ),
                    const DropdownMenuItem(
                        value: unknownVehicleId, child: Text('Other vehicle')),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _historyRange,
                  decoration: const InputDecoration(
                    labelText: 'Period',
                    prefixIcon: Icon(Icons.date_range_outlined),
                  ),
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
              ),
            ],
          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PullToRefresh(
                      onRefresh: () async => widget.onChanged(),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [buildHistoryList()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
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
