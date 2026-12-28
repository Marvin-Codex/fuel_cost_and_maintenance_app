import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_theme.dart';
import '../features/map/danger_zones.dart';
import '../features/map/map_api.dart';
import '../features/map/map_cache.dart';
import '../services/api_service.dart';
import '../services/units.dart';
import '../widgets/offline_notice.dart';
import '../widgets/place_search_field.dart';
import '../widgets/pull_to_refresh.dart';

class PlanTripPage extends StatefulWidget {
  const PlanTripPage({super.key, required this.api, this.cache});
  final ApiService api;
  final MapCache? cache;

  @override
  State<PlanTripPage> createState() => _PlanTripPageState();
}

class _PlanTripPageState extends State<PlanTripPage> {
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _consumptionController =
      TextEditingController(
          text: Units.current.consumptionValue(6.7)!.toStringAsFixed(1));
  final TextEditingController _priceController =
      TextEditingController(
          text: Units.current.pricePerVolumeValue(1.5).toStringAsFixed(2));
  bool _loading = false;
  bool _selectingOrigin = true;
  bool _locatingOrigin = false;
  bool _locatingDestination = false;
  String? _error;
  List<_RouteOption> _routes = const [];
  int _selectedIndex = 0;
  DangerZones _zones = DangerZones.empty;
  LatLng? _origin;
  LatLng? _destination;
  final MapController _mapController = MapController();
  late final MapApi _places = MapApi(widget.api, cache: widget.cache);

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
      setState(() => _error =
          'Pick a place from the suggestions, tap the map, or enter "lat, lon".');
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
          _error = offlineMessage('The trip planner');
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
        final consumption = Units.current.toLPer100Km(
            double.tryParse(_consumptionController.text.trim()) ?? 0);
        final price = Units.current.toPricePerLitre(
            double.tryParse(_priceController.text.trim()) ?? 0);
        final fuelCost = consumption > 0 && price > 0
            ? distanceKm * (consumption / 100.0) * price
            : null;
        return _RouteOption(
          points: points,
          distanceKm: distanceKm,
          durationMin: durationMin,
          fuelCost: fuelCost,
        );
      }).toList();
      setState(() {
        _loading = false;
        _routes = parsed;
        _selectedIndex = 0;
        _zones = DangerZones.empty;
      });
      if (parsed.isNotEmpty) {
        // Reported danger zones near the first route (alternatives run close to it).
        DangerZones.load(_places, DangerZones.sample(parsed.first.points))
            .then((zones) {
          if (mounted) setState(() => _zones = zones);
        });
      }
      if (parsed.isNotEmpty && parsed.first.points.isNotEmpty) {
        _mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: parsed.first.points,
            padding: const EdgeInsets.all(40),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = looksOffline(e)
            ? offlineMessage('The trip planner')
            : 'Route failed: $e';
      });
    }
  }

  /// Warning for the chosen route when it crosses reported danger zones.
  Widget _dangerCard() {
    if (_routes.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final hits = _zones.alongRoute(_routes[_selectedIndex].points);
    if (hits.isEmpty) return const SizedBox.shrink();
    final kinds = {for (final z in hits) z.info.label}.join(', ');
    final safer = [
      for (var i = 0; i < _routes.length; i++)
        if (i != _selectedIndex && _zones.alongRoute(_routes[i].points).isEmpty)
          i + 1
    ];
    return AppCard(
      color: scheme.errorContainer,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, color: scheme.error),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'This route passes ${hits.length} reported danger zone'
            '${hits.length == 1 ? '' : 's'} ($kinds).'
            '${safer.isEmpty ? '' : ' Route ${safer.first} avoids them.'} '
            'Reports come from other drivers and may be out of date.',
            style: TextStyle(color: scheme.onErrorContainer),
          ),
        ),
      ]),
    );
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
    final scheme = Theme.of(context).colorScheme;

    return PullToRefresh(
      onRefresh: () async {
        // Refresh the route if we have endpoints
        if (_origin != null && _destination != null) {
          await _plan();
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
        const OfflineBanner('The trip planner', margin: EdgeInsets.only(bottom: 12)),
        Text('Plan a trip', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Compare routes and estimate fuel consumption before you drive.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SectionHeader('Endpoints'),
        PlaceSearchField(
          api: _places,
          controller: _originController,
          labelText: 'Origin',
          hintText: 'Search a place, tap the map or use GPS',
          prefixIcon: const Icon(Icons.trip_origin, color: AppColors.ok),
          onTextChanged: (value) => setState(() {
            _origin = _parse(value);
            _routes = const [];
          }),
          onPicked: (point, _) {
            setState(() {
              _origin = point;
              _routes = const [];
            });
            _mapController.move(point, 14);
          },
          suffixIcon: IconButton(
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
          ),
        ),
        const SizedBox(height: 12),
        PlaceSearchField(
          api: _places,
          controller: _destinationController,
          labelText: 'Destination',
          hintText: 'Search a place, tap the map or use GPS',
          prefixIcon: const Icon(Icons.flag_rounded, color: AppColors.danger),
          onTextChanged: (value) => setState(() {
            _destination = _parse(value);
            _routes = const [];
          }),
          onPicked: (point, _) {
            setState(() {
              _destination = point;
              _routes = const [];
            });
            _mapController.move(point, 14);
          },
          suffixIcon: IconButton(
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
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _consumptionController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Consumption',
                  suffixText: Units.current.consumptionUnit,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _priceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Fuel price',
                  suffixText: Units.current.pricePerVolumeUnit,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _loading ? null : _plan,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.route_rounded),
          label: Text(_loading ? 'Planning route…' : 'Plan route'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: TextStyle(
              color: scheme.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 18),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: true,
              icon: Icon(Icons.trip_origin, size: 16),
              label: Text('Set origin on map'),
            ),
            ButtonSegment(
              value: false,
              icon: Icon(Icons.flag_outlined, size: 16),
              label: Text('Set destination'),
            ),
          ],
          selected: {_selectingOrigin},
          onSelectionChanged: (selection) =>
              setState(() => _selectingOrigin = selection.first),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap anywhere on the map to place the selected pin.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Container(
          height: 320,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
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
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'fuel_cost_and_maintenance_app',
              ),
              CircleLayer(circles: [
                for (final z in _zones.zones)
                  CircleMarker(
                    point: z.point,
                    radius: z.zoneRadiusM!.toDouble(),
                    useRadiusInMeter: true,
                    color: z.info.color.withOpacity(0.18),
                    borderColor: z.info.color.withOpacity(0.7),
                    borderStrokeWidth: 2,
                  ),
              ]),
              PolylineLayer(
                polylines: [
                  for (int i = 0; i < _routes.length; i++)
                    Polyline(
                      points: _routes[i].points,
                      strokeWidth: i == _selectedIndex ? 5 : 3.5,
                      color: i == _selectedIndex
                          ? AppColors.brand
                          : Colors.blueGrey.withOpacity(0.65),
                    ),
                ],
              ),
              if (_origin != null || _destination != null)
                MarkerLayer(
                  markers: [
                    if (_origin != null)
                      Marker(
                        point: _origin!,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.trip_origin,
                            color: AppColors.ok, size: 28),
                      ),
                    if (_destination != null)
                      Marker(
                        point: _destination!,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.flag_rounded,
                            color: AppColors.danger, size: 30),
                      ),
                  ],
                ),
              if (selected != null && selected.points.isNotEmpty)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: selected.points.first,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.place,
                          color: AppColors.ok, size: 32),
                    ),
                    Marker(
                      point: selected.points.last,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.flag_rounded,
                          color: AppColors.danger, size: 32),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (_routes.isNotEmpty) ...[
          _dangerCard(),
          const SectionHeader('Route alternatives'),
          for (int i = 0; i < _routes.length; i++)
            AppCard(
              padding: EdgeInsets.zero,
              color: i == _selectedIndex
                  ? scheme.primaryContainer
                  : scheme.surface,
              borderColor:
                  i == _selectedIndex ? scheme.primary : scheme.outlineVariant,
              onTap: () => setState(() => _selectedIndex = i),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: i == _selectedIndex
                      ? scheme.primary
                      : scheme.primary.withOpacity(0.14),
                  foregroundColor:
                      i == _selectedIndex ? scheme.onPrimary : scheme.primary,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                title: Text(
                  'Route ${i + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: i == _selectedIndex
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  '${Units.current.distance(_routes[i].distanceKm, digits: 1)} • '
                  '${_routes[i].durationMin.toStringAsFixed(0)} min'
                  '${_routes[i].fuelCost != null ? ' • ${_routes[i].fuelCost!.toStringAsFixed(2)} est. cost' : ''}',
                  style: TextStyle(
                    color: i == _selectedIndex
                        ? scheme.onPrimaryContainer.withOpacity(0.85)
                        : scheme.onSurfaceVariant,
                  ),
                ),
                trailing: i == _selectedIndex
                    ? Icon(Icons.check_circle_rounded, color: scheme.primary)
                    : null,
              ),
            ),
        ],
      ],
    ),
    );
  }
}

class _RouteOption {
  const _RouteOption({
    required this.points,
    required this.distanceKm,
    required this.durationMin,
    this.fuelCost,
  });
  final List<LatLng> points;
  final double distanceKm;
  final double durationMin;
  final double? fuelCost;
}
