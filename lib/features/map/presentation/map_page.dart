import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as flutter_map;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import 'map_controller.dart' as presentation_map_controller;
import 'widgets/add_place_sheet.dart';
import 'widgets/add_report_sheet.dart';
import 'widgets/category_chips.dart';
import 'widgets/packs_page.dart';
import 'widgets/place_marker.dart';
import 'widgets/report_marker.dart';
import '../domain/place.dart';
import '../domain/report.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageViewState();
}

class _MapPageViewState extends State<MapPage> with TickerProviderStateMixin {
  late final presentation_map_controller.MapController _mapController;
  late final flutter_map.MapController _flutterMapController;
  late final AnimationController _fabAnimationController;
  late final Animation<double> _fabAnimation;

  final List<LatLng> _selectedCells = [];
  final bool _showCategoryChips = true;
  final bool _showPacksButton = true;
  bool _isFabOpen = false;

  @override
  void initState() {
    super.initState();
    _mapController = context.read<presentation_map_controller.MapController>();
    _flutterMapController = flutter_map.MapController();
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(place.name)),
    );
  }

  void _onReportTap(MapReport report) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          report.note.isNotEmpty ? report.note : 'Report',
        ),
      ),
    );
  }

  void _onAddPlace() {
    _toggleFab();
    final controller =
        context.read<presentation_map_controller.MapController>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddPlaceSheet(
        categories: controller.categories,
        allSpecializations: controller.allSpecializations,
        initialLocation: _mapController.mapCenter,
        onSubmit: (payload) async {
          final categoryId = payload['category'] as String? ?? '';
          final category = controller.categories.firstWhere(
            (c) => c.id == categoryId,
            orElse: () => controller.categories.first,
          );
          final specIds = (payload['specializations'] as List<dynamic>? ?? [])
              .map((e) => e as String)
              .toSet();
          final specs = controller.allSpecializations
              .where((s) => specIds.contains(s.id))
              .toList();
          await _mapController.suggestPlace(
            MapPlace(
              id: 'local_${DateTime.now().millisecondsSinceEpoch}',
              category: category,
              specializations: specs,
              name: payload['name'] as String? ?? '',
              description: payload['description'] as String? ?? '',
              location: LatLng(
                payload['lat'] as double? ?? 0,
                payload['lng'] as double? ?? 0,
              ),
              addressText: payload['address_text'] as String?,
              phone: payload['phone'] as String?,
              whatsapp: payload['whatsapp'] as String?,
              email: payload['email'] as String?,
              hours: const {},
              attributes: const {},
              source: PlaceSource.user,
              status: PlaceStatus.pending,
              verified: false,
              ratingAvg: 0.0,
              ratingCount: 0,
              serverUpdatedAt: DateTime.now(),
            ),
          );
          await _mapController.refreshPlaces();
          if (context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  void _onAddReport() {
    _toggleFab();
    final controller =
        context.read<presentation_map_controller.MapController>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => AddReportSheet(
        reportTypeConfigs: controller.reportTypeConfigs,
        initialLocation: _mapController.mapCenter,
        onSubmit: (payload) async {
          final now = DateTime.now();
          final typeKey = payload['type'] as String? ?? '';
          await _mapController.createReport(
            MapReport(
              id: 'local_${now.millisecondsSinceEpoch}',
              type: ReportType.values.firstWhere(
                (t) => t.name == typeKey,
                orElse: () => ReportType.hazard,
              ),
              location: LatLng(
                payload['lat'] as double? ?? 0,
                payload['lng'] as double? ?? 0,
              ),
              radiusM: payload['radius_m'] as int? ?? 200,
              note: payload['note'] as String? ?? '',
              severity: payload['severity'] as int? ?? 1,
              source: ReportSource.user,
              createdAt: now,
              expiresAt: now.add(const Duration(hours: 24)),
              confirmations: 0,
              dismissals: 0,
              status: ReportStatus.active,
              serverUpdatedAt: now,
            ),
          );
          await _mapController.refreshReports();
          if (context.mounted) Navigator.pop(context);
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
    return Consumer<presentation_map_controller.MapController>(
      builder: (context, controller, child) {
        return Scaffold(
          body: Stack(
            children: [
              flutter_map.FlutterMap(
                mapController: _flutterMapController,
                options: flutter_map.MapOptions(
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
                  flutter_map.TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.fuelcost.maintenance.app',
                  ),
                  flutter_map.MarkerLayer(
                    markers: controller.places
                        .map((place) => buildPlaceMarker(
                              place: place,
                              onTap: () => _onPlaceTap(place),
                            ))
                        .toList(),
                  ),
                  flutter_map.MarkerLayer(
                    markers: controller.reports
                        .map((report) => buildReportMarker(
                              report: report,
                              onTap: () => _onReportTap(report),
                            ))
                        .toList(),
                  ),
                  if (_selectedCells.isNotEmpty)
                    flutter_map.PolygonLayer(
                      polygons: [
                        flutter_map.Polygon(
                          points: _selectedCells,
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.2),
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
              if (controller.state ==
                  presentation_map_controller.MapViewState.loading)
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
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => controller.clearErrorMessage(),
                            child: Text(
                              'Dismiss',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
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
