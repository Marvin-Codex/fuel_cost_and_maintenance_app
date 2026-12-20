import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../services/api_service.dart';
import 'map_api.dart';
import 'map_models.dart';

const LatLng _kampala = LatLng(0.3476, 32.5825);
const double _minRadiusM = 500;
const double _maxRadiusM = 50000;

String formatDistance(int? meters) {
  if (meters == null) return '';
  return meters < 1000 ? '$meters m' : '${(meters / 1000).toStringAsFixed(1)} km';
}

/// Community map: places near you with ratings, reviews and contacts.
///
/// Online-only for now. Reading is public; adding a place or a review needs a signed-in
/// account (the server enforces that). Moderation lives in [MapModerationPage] and is only
/// offered to staff.
class CommunityMapPage extends StatefulWidget {
  const CommunityMapPage({
    super.key,
    required this.api,
    required this.signedIn,
    this.isModerator = false,
  });

  final ApiService api;
  final bool signedIn;
  final bool isModerator;

  @override
  State<CommunityMapPage> createState() => _CommunityMapPageState();
}

class _CommunityMapPageState extends State<CommunityMapPage> {
  late final MapApi _map = MapApi(widget.api);
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  List<MapCategory> _categories = const [];
  final Set<String> _selectedSlugs = {};
  String _query = '';
  List<MapPlace> _places = const [];
  bool _loading = false;
  bool _locating = false;
  String? _error;

  LatLng? _center;
  double _radiusM = 5000;
  _FetchMark? _lastFetch;
  Timer? _debounce;
  DateTime? _pausedUntil;

  bool _adding = false;
  bool _reporting = false;
  List<RoadReport> _reports = const [];
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String get _filterKey => '${(_selectedSlugs.toList()..sort()).join(',')}|$_query';

  Future<void> _loadCategories() async {
    try {
      final categories = await _map.categories();
      if (!mounted) return;
      setState(() => _categories = categories);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _reportViewport(MapCamera camera) {
    final center = camera.center;
    final radius = const Distance()
        .as(LengthUnit.Meter, center, camera.visibleBounds.northEast)
        .clamp(_minRadiusM, _maxRadiusM)
        .toDouble();
    _center = center;
    _radiusM = radius;
    _scheduleFetch();
  }

  /// Debounced, skipped when the view barely moved, and paused after a 429, so a busy map
  /// can never hammer the API.
  void _scheduleFetch({bool force = false}) {
    _debounce?.cancel();
    var delay = const Duration(milliseconds: 600);
    final pausedUntil = _pausedUntil;
    if (pausedUntil != null) {
      final wait = pausedUntil.difference(DateTime.now());
      if (wait > delay) delay = wait;
    }
    _debounce = Timer(delay, () => _fetch(force: force));
  }

  Future<void> _fetch({bool force = false}) async {
    final center = _center;
    if (center == null || !mounted) return;
    final key = _filterKey;
    final last = _lastFetch;
    if (!force && last != null && last.key == key) {
      final moved = const Distance().as(LengthUnit.Meter, last.center, center);
      final ratio = _radiusM / last.radiusM;
      if (moved < last.radiusM * 0.25 && ratio > 0.7 && ratio < 1.4) return;
    }
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _map.nearby(
          lat: center.latitude,
          lng: center.longitude,
          radiusM: _radiusM,
          categories: _selectedSlugs.toList(),
          query: _query,
        ),
        _map.reportsNearby(
          lat: center.latitude,
          lng: center.longitude,
          radiusM: _radiusM,
        ),
      ]);
      final places = results[0] as List<MapPlace>;
      final reports = results[1] as List<RoadReport>;
      if (!mounted) return;
      _lastFetch = _FetchMark(center, _radiusM, key);
      setState(() {
        _places = places;
        _reports = reports;
        _error = null;
      });
    } on MapApiException catch (e) {
      if (!mounted) return;
      if (e.isRateLimited) {
        _pausedUntil =
            DateTime.now().add(Duration(seconds: e.retryAfterSeconds ?? 60));
        setState(() => _error =
            'Too many requests. Map updates resume in ${e.retryAfterSeconds ?? 60} s.');
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleCategory(String slug) {
    setState(() {
      if (!_selectedSlugs.remove(slug)) _selectedSlugs.add(slug);
    });
    _scheduleFetch(force: true);
  }

  void _submitSearch(String value) {
    setState(() => _query = value.trim());
    _scheduleFetch(force: true);
  }

  Future<void> _locateMe() async {
    setState(() => _locating = true);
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
        throw Exception('Location permission is required to centre the map on you.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      _mapController.move(LatLng(position.latitude, position.longitude), 15);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _startAdding() {
    if (!widget.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to add a place.')),
      );
      return;
    }
    setState(() {
      _adding = true;
      _selectedId = null;
    });
  }

  void _startReporting() {
    if (!widget.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to report a road issue.')),
      );
      return;
    }
    setState(() {
      _reporting = true;
      _adding = false;
      _selectedId = null;
    });
  }

  Future<void> _openReport(RoadReport report) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ReportSheet(
        api: _map,
        report: report,
        signedIn: widget.signedIn,
        isModerator: widget.isModerator,
      ),
    );
    if (mounted && changed == true) _scheduleFetch(force: true);
  }

  Future<void> _onMapTap(LatLng point) async {
    if (_reporting) {
      final posted = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _AddReportSheet(api: _map, point: point),
      );
      if (!mounted) return;
      setState(() => _reporting = false);
      if (posted == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report posted. Thank you!')),
        );
        _scheduleFetch(force: true);
      }
      return;
    }
    if (!_adding) {
      if (_selectedId != null) setState(() => _selectedId = null);
      return;
    }
    final created = await showModalBottomSheet<MapPlace>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _AddPlaceSheet(api: _map, categories: _categories, point: point),
    );
    if (!mounted) return;
    setState(() => _adding = false);
    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(created.isApproved
            ? 'Place added.'
            : 'Thanks! A moderator will review your place before it goes public.'),
      ));
      _scheduleFetch(force: true);
    }
  }

  Future<void> _openPlace(MapPlace place) async {
    setState(() => _selectedId = place.id);
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _PlaceSheet(
        api: _map,
        place: place,
        signedIn: widget.signedIn,
      ),
    );
    if (!mounted) return;
    setState(() => _selectedId = null);
    if (changed == true) _scheduleFetch(force: true);
  }

  void _openList() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          builder: (context, controller) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'In view (${_places.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: _places.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No places here yet. Zoom out, change the filters, or add one.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: controller,
                        itemCount: _places.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final place = _places[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: place.color,
                              child: Icon(place.icon, color: Colors.white, size: 20),
                            ),
                            title: Text(place.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${place.categoryName}${place.isApproved ? '' : ' · awaiting review'}',
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _Stars(value: place.ratingAvg, size: 14),
                                Text(formatDistance(place.distanceM),
                                    style: Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _mapController.move(place.point, 16);
                              _openPlace(place);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: _submitSearch,
            decoration: InputDecoration(
              hintText: 'Search by name or address',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        _submitSearch('');
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final c = _categories[i];
              return FilterChip(
                avatar: Icon(c.icon, size: 16, color: c.color),
                label: Text(c.name),
                selected: _selectedSlugs.contains(c.slug),
                onSelected: (_) => _toggleCategory(c.slug),
              );
            },
          ),
        ),
        if (_error != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_error!, style: TextStyle(color: scheme.onErrorContainer)),
          ),
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _kampala,
                  initialZoom: 13,
                  minZoom: 3,
                  maxZoom: 19,
                  onMapReady: () => _reportViewport(_mapController.camera),
                  onPositionChanged: (camera, _) => _reportViewport(camera),
                  onTap: (_, point) => _onMapTap(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'fuel_cost_and_maintenance_app',
                  ),
                  MarkerLayer(
                    markers: [
                      for (final place in _places)
                        Marker(
                          point: place.point,
                          width: 46,
                          height: 46,
                          child: GestureDetector(
                            onTap: (_adding || _reporting) ? null : () => _openPlace(place),
                            child: _Pin(
                              place: place,
                              selected: place.id == _selectedId,
                            ),
                          ),
                        ),
                      for (final report in _reports)
                        Marker(
                          point: report.point,
                          width: 40,
                          height: 40,
                          child: GestureDetector(
                            onTap: (_adding || _reporting)
                                ? null
                                : () => _openReport(report),
                            child: Semantics(
                              button: true,
                              label: report.info.label,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: report.info.color,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.white, width: 2),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x55000000),
                                      blurRadius: 5,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(report.info.icon,
                                    color: Colors.white, size: 22),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
              if (_loading)
                const Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(child: _UpdatingChip()),
                ),
              if (_adding || _reporting)
                Positioned(
                  top: 8,
                  left: 12,
                  right: 12,
                  child: Material(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _reporting
                                  ? 'Tap the map where the problem is.'
                                  : 'Tap the map where the place is.',
                              style: TextStyle(color: scheme.onPrimaryContainer),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              _adding = false;
                              _reporting = false;
                            }),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                bottom: 16,
                child: FilledButton.tonalIcon(
                  onPressed: _openList,
                  icon: const Icon(Icons.list_rounded),
                  label: Text('${_places.length} in view'),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton.small(
                      heroTag: null,
                      tooltip: 'My location',
                      onPressed: _locating ? null : _locateMe,
                      child: _locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton.small(
                      heroTag: null,
                      tooltip: 'Report road issue',
                      onPressed: _reporting ? null : _startReporting,
                      child: const Icon(Icons.report_problem_rounded),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton.extended(
                      heroTag: null,
                      onPressed: (_adding || _reporting) ? null : _startAdding,
                      icon: const Icon(Icons.add_location_alt_rounded),
                      label: const Text('Add place'),
                    ),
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

class _FetchMark {
  const _FetchMark(this.center, this.radiusM, this.key);
  final LatLng center;
  final double radiusM;
  final String key;
}

class _UpdatingChip extends StatelessWidget {
  const _UpdatingChip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(20),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('Updating…'),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.place, required this.selected});
  final MapPlace place;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final pending = !place.isApproved;
    return Semantics(
      button: true,
      label: '${place.name}, ${place.categoryName}',
      child: AnimatedScale(
        scale: selected ? 1.25 : 1,
        duration: const Duration(milliseconds: 160),
        child: Container(
          decoration: BoxDecoration(
            color: pending ? place.color.withOpacity(0.55) : place.color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Icon(place.icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.value, this.size = 16});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final filled = value.round();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= filled ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: const Color(0xFFF5A524),
          ),
      ],
    );
  }
}

/* ── place details ─────────────────────────────────────────── */

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({
    required this.api,
    required this.place,
    required this.signedIn,
  });

  final MapApi api;
  final MapPlace place;
  final bool signedIn;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  late final TextEditingController _text =
      TextEditingController(text: widget.place.myReview?.text ?? '');
  late int _rating = widget.place.myReview?.rating ?? 0;
  List<MapReview> _reviews = const [];
  bool _loadingReviews = true;
  bool _saving = false;
  bool _changed = false;
  late bool _hasMine = widget.place.myReview != null;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    try {
      final reviews = await widget.api.reviews(widget.place.id);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _loadingReviews = false;
      });
    } on MapApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingReviews = false;
      });
    }
  }

  Future<void> _save() async {
    if (_rating == 0) {
      setState(() => _error = 'Pick a star rating first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.api.saveReview(widget.place.id, _rating, _text.text.trim());
      if (!mounted) return;
      _changed = true;
      _hasMine = true;
      _notice = 'Thanks, your review is saved.';
      await _loadReviews();
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.api.deleteReview(widget.place.id);
      if (!mounted) return;
      _changed = true;
      _hasMine = false;
      _rating = 0;
      _text.clear();
      _notice = 'Your review was removed.';
      await _loadReviews();
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: place.color,
                    child: Icon(place.icon, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(place.name, style: textTheme.titleLarge),
                        Text(place.categoryName,
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (place.verified)
                    const Chip(
                      avatar: Icon(Icons.verified_rounded, size: 16),
                      label: Text('Verified'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (!place.isApproved)
                    const Chip(
                      label: Text('Awaiting review'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              Row(
                children: [
                  _Stars(value: place.ratingAvg),
                  const SizedBox(width: 8),
                  Text(
                    place.ratingCount == 0
                        ? 'No reviews yet'
                        : '${place.ratingAvg.toStringAsFixed(1)} (${place.ratingCount})',
                    style: textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  Text(formatDistance(place.distanceM), style: textTheme.bodySmall),
                ],
              ),
              if (place.addressText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(place.addressText),
              ],
              if (place.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(place.description),
              ],
              if (place.phone.isNotEmpty || place.whatsapp.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    if (place.phone.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _copy(context, place.phone, 'Phone number'),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text(place.phone),
                      ),
                    if (place.whatsapp.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _copy(context, place.whatsapp, 'WhatsApp number'),
                        icon: const Icon(Icons.chat_rounded, size: 18),
                        label: Text(place.whatsapp),
                      ),
                  ],
                ),
              ],
              if (widget.signedIn && place.isApproved)
                _FlagButton(api: widget.api, targetType: 'place', targetId: place.id),
              const SizedBox(height: 16),
              Text('Reviews', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              if (_loadingReviews)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_reviews.isEmpty)
                Text('Be the first to review this place.',
                    style: TextStyle(color: scheme.onSurfaceVariant))
              else
                for (final review in _reviews)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(review.isMine ? 'You' : review.author,
                                style: textTheme.titleSmall),
                            const SizedBox(width: 8),
                            _Stars(value: review.rating.toDouble(), size: 14),
                          ],
                        ),
                        if (review.text.isNotEmpty) Text(review.text),
                        if (widget.signedIn && !review.isMine)
                          _FlagButton(
                            api: widget.api,
                            targetType: 'review',
                            targetId: review.id,
                            label: 'Report review',
                          ),
                      ],
                    ),
                  ),
              const Divider(height: 28),
              if (!place.isApproved)
                Text('Reviews open once a moderator approves this place.',
                    style: TextStyle(color: scheme.onSurfaceVariant))
              else if (!widget.signedIn)
                Text('Sign in to leave a review.',
                    style: TextStyle(color: scheme.onSurfaceVariant))
              else ...[
                Text(_hasMine ? 'Update your review' : 'Write a review',
                    style: textTheme.titleMedium),
                Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: '$i star${i > 1 ? 's' : ''}',
                        onPressed: _saving ? null : () => setState(() => _rating = i),
                        icon: Icon(
                          i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: const Color(0xFFF5A524),
                          size: 30,
                        ),
                      ),
                  ],
                ),
                TextField(
                  controller: _text,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: const InputDecoration(hintText: 'What was it like? (optional)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving…' : 'Save review'),
                    ),
                    if (_hasMine) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _saving ? null : _delete,
                        child: const Text('Delete'),
                      ),
                    ],
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],
              if (_notice != null) ...[
                const SizedBox(height: 8),
                Text(_notice!, style: TextStyle(color: scheme.primary)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copied.')));
  }
}

/* ── add a place ───────────────────────────────────────────── */

class _AddPlaceSheet extends StatefulWidget {
  const _AddPlaceSheet({
    required this.api,
    required this.categories,
    required this.point,
  });

  final MapApi api;
  final List<MapCategory> categories;
  final LatLng point;

  @override
  State<_AddPlaceSheet> createState() => _AddPlaceSheetState();
}

class _AddPlaceSheetState extends State<_AddPlaceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  late String? _category =
      widget.categories.isEmpty ? null : widget.categories.first.slug;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _category == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await widget.api.createPlace({
        'category': _category,
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'address_text': _address.text.trim(),
        'description': _description.text.trim(),
        'latitude': widget.point.latitude,
        'longitude': widget.point.longitude,
      });
      if (!mounted) return;
      Navigator.pop(context, created);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add a place', style: Theme.of(context).textTheme.titleLarge),
              Text(
                '${widget.point.latitude.toStringAsFixed(5)}, ${widget.point.longitude.toStringAsFixed(5)}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final c in widget.categories)
                    DropdownMenuItem(
                      value: c.slug,
                      child: Text(c.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _saving ? null : (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                maxLength: 150,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
              ),
              TextFormField(
                controller: _phone,
                maxLength: 30,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone (optional)'),
              ),
              TextFormField(
                controller: _address,
                maxLength: 255,
                decoration:
                    const InputDecoration(labelText: 'Address or landmark (optional)'),
              ),
              TextFormField(
                controller: _description,
                maxLength: 2000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description (optional)'),
              ),
              Text(
                'New places are checked by a moderator before everyone can see them.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: Text(_saving ? 'Submitting…' : 'Submit place'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/* ── road reports ──────────────────────────────────────────── */

String _timeLeft(DateTime? expires) {
  if (expires == null) return '';
  final mins = expires.difference(DateTime.now()).inMinutes;
  if (mins <= 0) return 'under a minute';
  if (mins < 60) return '$mins min';
  final hours = (mins / 60).round();
  return hours < 48 ? '$hours h' : '${(hours / 24).round()} days';
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.api,
    required this.report,
    required this.signedIn,
    required this.isModerator,
  });

  final MapApi api;
  final RoadReport report;
  final bool signedIn;
  final bool isModerator;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: r.info.color,
                child: Icon(r.info.icon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.info.label,
                        style: Theme.of(context).textTheme.titleLarge),
                    Text(
                      '${r.distanceM != null ? '${formatDistance(r.distanceM)} away · ' : ''}expires in about ${_timeLeft(r.expiresAt)}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (r.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(r.note),
          ],
          const SizedBox(height: 8),
          Text('${r.confirmCount} confirmed · ${r.clearCount} say it is cleared',
              style: TextStyle(color: scheme.onSurfaceVariant)),
          if (widget.signedIn && !r.isMine)
            _FlagButton(api: widget.api, targetType: 'road_report', targetId: r.id),
          if (widget.isModerator && r.submittedBy != null)
            Text('Reported by ${r.submittedBy}',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (!widget.signedIn)
            Text('Sign in to confirm or clear reports.',
                style: TextStyle(color: scheme.onSurfaceVariant))
          else if (r.isMine)
            OutlinedButton(
              onPressed: _busy ? null : () => _run(() => widget.api.resolveReport(r.id)),
              child: const Text('Mark as cleared'),
            )
          else
            Row(
              children: [
                FilledButton(
                  onPressed: (_busy || r.myVote == 'confirm')
                      ? null
                      : () => _run(() => widget.api.voteReport(r.id, 'confirm')),
                  child: const Text('Still there'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: (_busy || r.myVote == 'clear')
                      ? null
                      : () => _run(() => widget.api.voteReport(r.id, 'clear')),
                  child: const Text('It is cleared'),
                ),
              ],
            ),
          if (widget.isModerator) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => _run(() => widget.api.hideReport(r.id)),
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              child: const Text('Hide report (moderator)'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
        ],
      ),
    );
  }
}

class _AddReportSheet extends StatefulWidget {
  const _AddReportSheet({required this.api, required this.point});
  final MapApi api;
  final LatLng point;

  @override
  State<_AddReportSheet> createState() => _AddReportSheetState();
}

class _AddReportSheetState extends State<_AddReportSheet> {
  final _note = TextEditingController();
  String _kind = 'accident';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.createReport(
        kind: _kind,
        note: _note.text.trim(),
        lat: widget.point.latitude,
        lng: widget.point.longitude,
      );
      if (mounted) Navigator.pop(context, true);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report a road condition',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'What is it?'),
              items: [
                for (final k in reportKinds)
                  DropdownMenuItem(
                    value: k.value,
                    child: Row(
                      children: [
                        Icon(k.icon, color: k.color, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(k.label, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
              ],
              onChanged: _saving ? null : (v) => setState(() => _kind = v ?? _kind),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 280,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            Text(
              'Reports disappear on their own after a while unless others confirm them.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Posting…' : 'Post report'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


/* ── flagging ──────────────────────────────────────────────── */

/// "Report a problem" with a reason picker. Only built for signed-in users; the server also
/// refuses own content, hidden items and repeat flags, and its message is shown as-is.
class _FlagButton extends StatefulWidget {
  const _FlagButton({
    required this.api,
    required this.targetType,
    required this.targetId,
    this.label = 'Report a problem',
  });

  final MapApi api;
  final String targetType;
  final String targetId;
  final String label;

  @override
  State<_FlagButton> createState() => _FlagButtonState();
}

class _FlagButtonState extends State<_FlagButton> {
  bool _sending = false;
  bool _done = false;
  String? _error;

  Future<void> _pick() async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('What is wrong?',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            for (final (value, label) in flagReasons)
              ListTile(
                title: Text(label),
                onTap: () => Navigator.pop(sheetContext, value),
              ),
          ],
        ),
      ),
    );
    if (reason == null || !mounted) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.flag(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: reason,
      );
      if (mounted) setState(() => _done = true);
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_done) {
      return Text('Thanks, a moderator will take a look.',
          style: TextStyle(color: scheme.primary));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: _sending ? null : _pick,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(widget.label),
        ),
        if (_error != null)
          Text(_error!, style: TextStyle(color: scheme.error)),
      ],
    );
  }
}
