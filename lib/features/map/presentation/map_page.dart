import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' hide MapController;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import 'map_controller.dart';
import 'widgets/add_place_sheet.dart';
import 'widgets/add_report_sheet.dart';
import 'widgets/category_chips.dart';
import 'widgets/packs_page.dart';
import 'widgets/place_marker.dart';
import 'widgets/report_marker.dart';
import '../../data/map_repository.dart';
import '../../domain/place.dart';
import '../../domain/report.dart';
import '../../domain/specialization.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageViewState();
}

class _MapPageViewState extends State<MapPage> with TickerProviderStateMixin {
  late final MapController _mapController;
  late final FlutterMapController _flutterMapController;
  late final AnimationController _fabAnimationController;
  late final Animation<double> _fabAnimation;

  final List<LatLng> _selectedCells = [];
  bool _showCategoryChips = true;
  bool _showPacksButton = true;
  bool _isFabOpen = false;

  @override
  void initState() {
    super.initState();
    _mapController = context.read<MapController>();
    _flutterMapController = FlutterMapController();
    _fabAnimationController = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _fabAnimation = CurvedAnimation(
      parent: _fabAnimationController,
      curve: Curves.easeInOut,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapController.initialize();
    });
  }

  @override
  void dispose() {
    _fabAnimationController.dispose();
    super.dispose();
  }

  void _toggleFab() {
    setState(() {
      _isFabOpen = !_isFabOpen;
      if (_isFabOpen) {
        _fabAnimationController.forward();
      } else {
        _fabAnimationController.reverse();
      }
    });
  }

  void _onPlaceTap(MapPlace place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddPlaceSheet(
        initialPlace: place,
        onSaved: (savedPlace) {
          _mapController.refreshPlaces();
          Navigator.pop(context);
        },
      ),
    );
  }

  void _onReportTap(MapReport report) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddReportSheet(
        initialReport: report,
        onSaved: (savedReport) {
          _mapController.refreshReports();
          Navigator.pop(context);
        },
      ),
    );
  }

  void _onAddPlace() {
    _toggleFab();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddPlaceSheet(
        onSaved: (savedPlace) {
          _mapController.refreshPlaces();
          Navigator.pop(context);
        },
      ),
    );
  }

  void _onAddReport() {
    _toggleFab();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddReportSheet(
        onSaved: (savedReport) {
          _mapController.refreshReports();
          Navigator.pop(context);
        },
      ),
    );
  }

  void _onPacksPressed() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PacksPage()),
    );
  }

  void _onMapTap(LatLng position) {
    if (_isFabOpen) {
      _toggleFab();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MapController>(
      builder: (context, controller, child) {
        return Scaffold(
          body: Stack(
            children: [
              FlutterMap(
                mapController: _flutterMapController,
                options: MapOptions(
                  initialCenter: controller.mapCenter,
                  initialZoom: 13.0,
                  minZoom: 3.0,
                  maxZoom: 19.0,
                  onTap: (_, position) => _onMapTap(position),
                  onPositionChanged: (position, hasGesture) {
                    if (hasGesture) {
                      controller.setMapCenter(position.center);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.fuelcost.maintenance.app',
                  ),
                  MarkerLayer(
                    markers: controller.places
                        .map((place) => buildPlaceMarker(
                              place: place,
                              onTap: () => _onPlaceTap(place),
                            ))
                        .toList(),
                  ),
                  MarkerLayer(
                    markers: controller.reports
                        .map((report) => buildReportMarker(
                              report: report,
                              onTap: () => _onReportTap(report),
                            ))
                        .toList(),
                  ),
                  if (_selectedCells.isNotEmpty)
                    PolygonLayer(
                      polygons: [
                        Polygon(
                          points: _selectedCells,
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                          borderColor: Theme.of(context).colorScheme.primary,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                ],
              ),
              if (_showCategoryChips)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 16,
                  right: 16,
                  child: CategoryChips(
                    categories: controller.categories,
                    selectedCategoryIds: controller.selectedCategoryIds.toSet(),
                    onCategoryTap: (categoryId) {
                      _mapController.toggleCategory(categoryId);
                    },
                    onSpecializationTap: (specId) {
                      _mapController.toggleSpecialization(specId);
                    },
                    allSpecializations: controller.allSpecializations,
                  ),
                ),
              if (_showPacksButton && controller.packs.isNotEmpty)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 16,
                  right: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'packs',
                    onPressed: _onPacksPressed,
                    child: const Icon(Icons.download),
                  ),
                ),
              Positioned(
                bottom: 16,
                right: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: _fabAnimation,
                      child: FloatingActionButton(
                        heroTag: 'add_place',
                        onPressed: _onAddPlace,
                        child: const Icon(Icons.add_location),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ScaleTransition(
                      scale: _fabAnimation,
                      child: FloatingActionButton(
                        heroTag: 'add_report',
                        onPressed: _onAddReport,
                        child: const Icon(Icons.report),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton(
                      heroTag: 'main_fab',
                      onPressed: _toggleFab,
                      child: AnimatedRotation(
                        turns: _isFabOpen ? 0.125 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: const Icon(Icons.add),
                      ),
                    ),
                  ],
                ),
              ),
              if (controller.state == MapViewState.loading)
                const Center(child: CircularProgressIndicator()),
              if (controller.errorMessage != null)
                Positioned(
                  bottom: 100,
                  left: 16,
                  right: 16,
                  child: Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              controller.errorMessage!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => controller.clearErrorMessage(),
                            child: Text(
                              'Dismiss',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}