import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_theme.dart';
import '../services/api_service.dart';

class PlanTripPage extends StatefulWidget {
  const PlanTripPage({super.key, required this.api});
  final ApiService api;
  @override
  State<PlanTripPage> createState() => _PlanTripPageState();
}

class _PlanTripPageState extends State<PlanTripPage> {
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _consumptionController =
      TextEditingController(text: '6.7');
  final TextEditingController _priceController =
      TextEditingController(text: '1.50');
  bool _loading = false;
  bool _selectingOrigin = true;
  bool _locatingOrigin = false;
  bool _locatingDestination = false;
  String? _error;
  List<_RouteOption> _routes = const [];
  int _selectedIndex = 0;
  LatLng? _origin;
  LatLng? _destination;
  final MapController _mapController = MapController();
  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _consumptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation({required bool origin}) async {
    setState(() {
      _error = null;
      if (origin) {
        _locatingOrigin = true;
      } else {
        _locatingDestination = true;
      }
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on location services and try again.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
            'Location permission is required to use current location.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final point = LatLng(position.latitude, position.longitude);
      final coordinates = _formatPoint(point);
      if (!mounted) return;
      setState(() {
        if (origin) {
          _origin = point;
          _originController.text = coordinates;
        } else {
          _destination = point;
          _destinationController.text = coordinates;
        }
      });
      _mapController.move(point, 14);
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          if (origin) {
            _locatingOrigin = false;
          } else {
            _locatingDestination = false;
          }
        });
      }
    }
  }

  String _formatPoint(LatLng point) =>
      '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';

  void _selectMapPoint(LatLng point) {
    setState(() {
      if (_selectingOrigin) {
        _origin = point;
        _originController.text = _formatPoint(point);
      } else {
        _destination = point;
        _destinationController.text = _formatPoint(point);
      }
      _routes = const [];
    });
  }

  Future<void> _plan() async {
    final origin = _parse(_originController.text) ?? _origin;
    final destination = _parse(_destinationController.text) ?? _destination;
    if (origin == null || destination == null) {
      setState(() => _error = 'Enter coordinates as "lat, lon".');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _routes = const [];
    });
    final coordinates =
        '${origin.longitude.toStringAsFixed(6)},${origin.latitude.toStringAsFixed(6)};${destination.longitude.toStringAsFixed(6)},${destination.latitude.toStringAsFixed(6)}';
    try {
      final data = await widget.api.planRoute(coordinates, alternatives: true);
      if (data == null) {
        setState(() {
          _loading = false;
          _error = 'Could not plan route.';
        });
        return;
      }
      final routes = (data['routes'] as List?) ?? const [];
      final parsed = routes.map((r) {
        final route = r as Map<String, dynamic>;
        final geometry = route['geometry'] as Map<String, dynamic>?;
        final coords = (geometry?['coordinates'] as List?) ?? const [];
        final points = coords.map((c) {
          final pair = c as List;
          return LatLng(
              (pair[1] as num).toDouble(), (pair[0] as num).toDouble());
        }).toList();
        final distanceKm =
            ((route['distance'] as num?)?.toDouble() ?? 0) / 1000;
        final durationMin = ((route['duration'] as num?)?.toDouble() ?? 0) / 60;
        final consumption =
            double.tryParse(_consumptionController.text.trim()) ?? 0;
        final price = double.tryParse(_priceController.text.trim()) ?? 0;
        final fuelCost = consumption > 0 && price > 0
            ? distanceKm * (consumption / 100.0) * price
            : null;
        return _RouteOption(
            points: points,
            distanceKm: distanceKm,
            durationMin: durationMin,
            fuelCost: fuelCost);
      }).toList();
      setState(() {
        _loading = false;
        _routes = parsed;
        _selectedIndex = 0;
      });
      if (parsed.isNotEmpty && parsed.first.points.isNotEmpty) {
        _mapController.fitCamera(CameraFit.coordinates(
            coordinates: parsed.first.points,
            padding: const EdgeInsets.all(40)));
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Route failed: $e';
      });
    }
  }

  LatLng? _parse(String value) {
    final parts = value.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lon = double.tryParse(parts[1].trim());
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    return LatLng(lat, lon);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _routes.isNotEmpty ? _routes[_selectedIndex] : null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Plan a trip',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Compare routes and pick the best one.'),
        const SizedBox(height: 12),
        SectionHeader('Origin', action: IconButton(
          tooltip: 'Use current location as origin',
          onPressed: _locatingOrigin
              ? null
              : () => _useCurrentLocation(origin: true),
          icon: _locatingOrigin
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
        )),
        const SizedBox(height: 12),
        TextField(
          controller: _originController,
          onChanged: (value) => setState(() {
            _origin = _parse(value);
            _routes = const [];
          }),
          decoration: const InputDecoration(
            labelText: 'Origin (lat, lon)',
            hintText: 'Choose on map or enter coordinates',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _consumptionController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Consumption (L/100 km)'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _priceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Fuel price (/L)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionHeader(
          'Destination',
          action: IconButton(
            tooltip: 'Use current location as destination',
            onPressed: _locatingDestination
                ? null
                : () => _useCurrentLocation(origin: false),
            icon: _locatingDestination
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
        ),
        TextField(
          controller: _destinationController,
          onChanged: (value) => setState(() {
            _destination = _parse(value);
            _routes = const [];
          }),
          decoration: const InputDecoration(
            labelText: 'Destination (lat, lon)',
            hintText: 'Choose on map or enter coordinates',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : _plan,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.route_outlined),
          label: Text(_loading ? 'Planning...' : 'Plan route'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.red))
        ],
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Pick origin')),
            ButtonSegment(value: false, label: Text('Pick destination')),
          ],
          selected: {_selectingOrigin},
          onSelectionChanged: (selection) =>
              setState(() => _selectingOrigin = selection.first),
        ),
        const SizedBox(height: 8),
        const Text('Tap the map to set the selected endpoint.'),
        const SizedBox(height: 8),
        SizedBox(
          height: 320,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter:
                    _origin ?? _destination ?? const LatLng(0.3476, 32.5825),
                initialZoom: _origin != null || _destination != null ? 12 : 6,
                onTap: (_, point) => _selectMapPoint(point),
              ),
              children: [
                TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'fuel_cost_and_maintenance_app'),
                PolylineLayer(polylines: [
                  for (int i = 0; i < _routes.length; i++)
                    Polyline(
                        points: _routes[i].points,
                        strokeWidth: i == _selectedIndex ? 5 : 3,
                        color: i == _selectedIndex
                            ? const Color(0xFF0C5B55)
                            : Colors.grey)
                ]),
                if (_origin != null || _destination != null)
                  MarkerLayer(markers: [
                    if (_origin != null)
                      Marker(
                        point: _origin!,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.trip_origin,
                            color: Colors.green, size: 28),
                      ),
                    if (_destination != null)
                      Marker(
                        point: _destination!,
                        width: 40,
                        height: 40,
                        child:
                            const Icon(Icons.flag, color: Colors.red, size: 30),
                      ),
                  ]),
                if (selected != null && selected.points.isNotEmpty)
                  MarkerLayer(markers: [
                    Marker(
                        point: selected.points.first,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.place,
                            color: Colors.green, size: 32)),
                    Marker(
                        point: selected.points.last,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.flag,
                            color: Colors.red, size: 32)),
                  ]),
              ],
            ),
          ),
        ),
        if (_routes.isNotEmpty) ...[
          const SizedBox(height: 12),
          const SectionHeader('Alternatives'),
          const SizedBox(height: 8),
          for (int i = 0; i < _routes.length; i++)
            AppCard(
              color: i == _selectedIndex ? const Color(0xFFE6F2F0) : null,
              child: ListTile(
                onTap: () => setState(() => _selectedIndex = i),
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text('Route ${i + 1}'),
                subtitle: Text(
                  '${_routes[i].distanceKm.toStringAsFixed(1)} km • ${_routes[i].durationMin.toStringAsFixed(0)} min${_routes[i].fuelCost != null ? ' • ${_routes[i].fuelCost!.toStringAsFixed(2)} est. cost' : ''}',
                ),
                trailing: i == _selectedIndex
                    ? const Icon(Icons.check_circle, color: Color(0xFF0C5B55))
                    : null,
              ),
            ),
        ],
      ],
    );
  }
}

class _RouteOption {
  const _RouteOption(
      {required this.points,
      required this.distanceKm,
      required this.durationMin,
      this.fuelCost});
  final List<LatLng> points;
  final double distanceKm;
  final double durationMin;
  final double? fuelCost;
}
