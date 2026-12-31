import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'map_icon_size.dart';
import 'photo_gallery.dart';
import 'media_outbox.dart';
import 'video_prep.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../services/api_service.dart';
import 'map_api.dart';
import 'map_cache.dart';
import 'map_models.dart';

const LatLng _kampala = LatLng(0.3476, 32.5825);
const double _minRadiusM = 500;
const double _maxRadiusM = 50000;
const double _fetchPadding = 1.5;
const int _fetchLimit = 200;

String formatDistance(int? meters) {
  if (meters == null) return '';
  return meters < 1000 ? '$meters m' : '${(meters / 1000).toStringAsFixed(1)} km';
}

/// Community map: places near you with ratings, reviews and contacts.
///
/// Works offline: what you have seen is kept on the device, and reports, places, prices,
/// votes, flags and reviews made without a connection are saved and sent later. Reading is public; adding a place or a review needs a signed-in
/// account (the server enforces that). Moderation lives in [MapModerationPage] and is only
/// offered to staff.
class CommunityMapPage extends StatefulWidget {
  const CommunityMapPage({
    super.key,
    required this.api,
    required this.signedIn,
    this.isModerator = false,
    this.cache,
  });

  /// Offline storage. Without it the map works online only.
  final MapCache? cache;
  final ApiService api;
  final bool signedIn;
  final bool isModerator;

  @override
  State<CommunityMapPage> createState() => _CommunityMapPageState();
}

class _CommunityMapPageState extends State<CommunityMapPage> {
  late final MapApi _map = MapApi(widget.api, cache: widget.cache);
  Future<void> _cacheReady = Future.value();
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  void _iconSizeChanged() {
    if (mounted) setState(() {});
  }

  List<MapCategory> _categories = const [];
  final Set<String> _selectedSlugs = {};
  List<Specialization> _specializations = const [];
  final Set<String> _selectedSpecs = {};
  String _query = '';
  List<MapPlace> _places = const [];
  bool _loading = false;
  bool _locating = false;
  String? _error;

  LatLng? _center;
  double _radiusM = 5000;
  LatLngBounds? _bounds;

  /// Where the user is, once known: drawn as the blue pin and used to sort "In view".
  LatLng? _user;

  /// True until the first location attempt finishes, so the first fetch happens where the
  /// user is instead of loading Kampala and then jumping.
  bool _initialLocating = true;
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
    MapIconSize.current.addListener(_iconSizeChanged);
    _map.onQueued = (message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    };
    _cacheReady = _bindCache();
    _loadCategories();
    _connectivity = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) _syncNow();
    });
  }

  /// Ties the offline data to the signed-in account (switching accounts wipes it).
  Future<void> _bindCache() async {
    final cache = widget.cache;
    if (cache == null) return;
    try {
      final profile = await widget.api.getCachedUserProfile();
      final id = profile?['id']?.toString();
      await cache.bindOwner(widget.signedIn && id != null && id.isNotEmpty ? id : 'anon');
      await _map.refreshPending();
      if (widget.signedIn) unawaited(_syncNow(quiet: true));
    } catch (_) {
      // Offline storage is optional; the online map still works.
    }
  }

  /// Sends writes saved while offline, then refreshes the map.
  Future<void> _syncNow({bool quiet = false}) async {
    if (!widget.signedIn || !mounted) return;
    await _cacheReady;
    if (_map.pendingWrites.value == 0) return;
    final sent = await _map.flushOutbox();
    if (!mounted) return;
    if (sent > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(sent == 1 ? 'Sent 1 saved change.' : 'Sent $sent saved changes.')));
      _scheduleFetch(force: true);
    } else if (!quiet && _map.pendingWrites.value > 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Still waiting for a connection. Your changes are safe on this phone.')));
    }
  }

  @override
  void dispose() {
    MapIconSize.current.removeListener(_iconSizeChanged);
    _connectivity?.cancel();
    _map.onQueued = null;
    _debounce?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String get _filterKey =>
      '${(_selectedSlugs.toList()..sort()).join(',')}|${(_selectedSpecs.toList()..sort()).join(',')}|$_query';

  Future<void> _loadCategories() async {
    await _cacheReady;
    try {
      final categories = await _map.categories();
      if (!mounted) return;
      setState(() => _categories = categories);
      // Specialties are a nice-to-have filter: a failure here must not block the map.
      try {
        final specs = await _map.specializations();
        if (mounted) setState(() => _specializations = specs);
      } on MapApiException {
        // ignore
      }
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  double _zoom = 15;

  /// Scales a marker dimension: only "Auto" follows the zoom level.
  double _s(double v) => v * MapIconSize.current.value.factor(_zoom);

  void _reportViewport(MapCamera camera) {
    final before = _s(100).round();
    _zoom = camera.zoom;
    if (_s(100).round() != before && mounted) setState(() {});
    final center = camera.center;
    final radius = const Distance()
        .as(LengthUnit.Meter, center, camera.visibleBounds.northEast)
        .clamp(_minRadiusM, _maxRadiusM)
        .toDouble();
    _center = center;
    _radiusM = radius;
    _bounds = camera.visibleBounds;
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
    if (center == null || !mounted || _initialLocating) return;
    await _cacheReady;
    if (!mounted) return;
    final key = _filterKey;
    final last = _lastFetch;
    // Fetch more than what is on screen, so small pans never reveal places that were not loaded.
    final fetchRadius = (_radiusM * _fetchPadding).clamp(_minRadiusM, _maxRadiusM).toDouble();
    if (!force && last != null && last.key == key) {
      // Skip only when the new view is still entirely inside what was already fetched.
      final moved = const Distance().as(LengthUnit.Meter, last.center, center);
      if (moved + _radiusM <= last.fetchRadiusM) return;
    }
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _map.nearby(
          lat: center.latitude,
          lng: center.longitude,
          radiusM: fetchRadius,
          limit: _fetchLimit,
          categories: _selectedSlugs.toList(),
          query: _query,
          specializations: _selectedSpecs.toList(),
        ),
        // Road reports are secondary: if they fail the places must still load. Rate limits
        // still propagate so the back-off applies.
        _map
            .reportsNearby(
              lat: center.latitude,
              lng: center.longitude,
              radiusM: fetchRadius,
            )
            .catchError((Object e) {
          if (e is MapApiException && e.isRateLimited) throw e;
          return <RoadReport>[];
        }),
      ]);
      final places = results[0] as List<MapPlace>;
      final reports = results[1] as List<RoadReport>;
      if (!mounted) return;
      _lastFetch = _FetchMark(center, fetchRadius, key);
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
      if (!_selectedSlugs.contains('mechanic')) _selectedSpecs.clear();
    });
    _scheduleFetch(force: true);
  }

  void _submitSearch(String value) {
    setState(() => _query = value.trim());
    _scheduleFetch(force: true);
  }

  Future<LatLng> _currentPosition() async {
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
    return LatLng(position.latitude, position.longitude);
  }

  /// Runs once when the map is ready: open on the user's position with a pin, or stay on
  /// Kampala (with a hint) when location is unavailable.
  Future<void> _locateOnOpen() async {
    try {
      final here = await _currentPosition();
      if (!mounted) return;
      setState(() => _user = here);
      _mapController.move(here, 15);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Showing Kampala. Allow location access to open the map where you are.'),
        ),
      );
    } finally {
      if (mounted) {
        _initialLocating = false;
        _reportViewport(_mapController.camera);
        _scheduleFetch(force: true);
      }
    }
  }

  Future<void> _locateMe() async {
    setState(() => _locating = true);
    try {
      final here = await _currentPosition();
      if (!mounted) return;
      setState(() => _user = here);
      _mapController.move(here, 15);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Exactly what is inside the map frame right now, nearest first: to the user when their
  /// position is known, otherwise to the middle of the map.
  List<({MapPlace place, double meters})> get _inView {
    final bounds = _bounds;
    final origin = _user ?? _center;
    final visible = bounds == null
        ? _places
        : _places.where((p) => bounds.contains(p.point)).toList();
    final rows = [
      for (final p in visible)
        (
          place: p,
          meters: origin == null
              ? (p.distanceM ?? 0).toDouble()
              : const Distance().as(LengthUnit.Meter, origin, p.point),
        ),
    ];
    rows.sort((a, b) => a.meters.compareTo(b.meters));
    return rows;
  }

  /// Road reports inside the frame, nearest first (same rule as [_inView]).
  List<({RoadReport report, double meters})> get _reportsInView {
    final bounds = _bounds;
    final origin = _user ?? _center;
    final rows = [
      for (final r in _reports)
        if (bounds == null || bounds.contains(r.point))
          (
            report: r,
            meters: origin == null
                ? (r.distanceM ?? 0).toDouble()
                : const Distance().as(LengthUnit.Meter, origin, r.point),
          ),
    ];
    rows.sort((a, b) => a.meters.compareTo(b.meters));
    return rows;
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
        specializations: _specializations,
      ),
    );
    if (!mounted) return;
    setState(() => _selectedId = null);
    if (changed == true) _scheduleFetch(force: true);
  }

  void _openList() {
    final rows = _inView; // a snapshot of what is on screen when the list is opened
    final reportRows = _reportsInView;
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
                  'In view (${rows.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: rows.isEmpty && reportRows.isEmpty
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
                        itemCount: rows.length + (reportRows.isEmpty ? 0 : reportRows.length + 1),
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          if (i >= rows.length) {
                            if (i == rows.length) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                                child: Text('Road reports (${reportRows.length})',
                                    style: Theme.of(context).textTheme.titleMedium),
                              );
                            }
                            final row = reportRows[i - rows.length - 1];
                            final r = row.report;
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: r.info.color,
                                child: Icon(r.info.icon, color: Colors.white, size: 20),
                              ),
                              title: Text(r.info.label),
                              subtitle: r.note.isEmpty
                                  ? null
                                  : Text(r.note, maxLines: 1, overflow: TextOverflow.ellipsis),
                              trailing: Text(formatDistance(row.meters.round()),
                                  style: Theme.of(context).textTheme.bodySmall),
                              onTap: () {
                                Navigator.pop(sheetContext);
                                _mapController.move(r.point, 16);
                                _openReport(r);
                              },
                            );
                          }
                          final place = rows[i].place;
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
                                Text(formatDistance(rows[i].meters.round()),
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
        if (_selectedSlugs.contains('mechanic') && _specializations.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: _specializations.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final sp = _specializations[i];
                return FilterChip(
                  label: Text(sp.name),
                  selected: _selectedSpecs.contains(sp.slug),
                  onSelected: (on) {
                    setState(() {
                      on ? _selectedSpecs.add(sp.slug) : _selectedSpecs.remove(sp.slug);
                    });
                    _scheduleFetch(force: true);
                  },
                );
              },
            ),
          ),
        ValueListenableBuilder<bool>(
          valueListenable: _map.offline,
          builder: (context, off, _) => off
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(Icons.cloud_off, size: 18, color: scheme.onSecondaryContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Offline. Showing places and reports saved on this phone.',
                        style: TextStyle(color: scheme.onSecondaryContainer),
                      ),
                    ),
                  ]),
                )
              : const SizedBox.shrink(),
        ),
        ValueListenableBuilder<int>(
          valueListenable: _map.pendingWrites,
          builder: (context, n, _) => n > 0
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(Icons.sync, size: 18, color: scheme.onTertiaryContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        n == 1 ? '1 change waiting to send' : '$n changes waiting to send',
                        style: TextStyle(color: scheme.onTertiaryContainer),
                      ),
                    ),
                    TextButton(onPressed: _syncNow, child: const Text('Send now')),
                  ]),
                )
              : const SizedBox.shrink(),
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
                  onMapReady: () {
                    _reportViewport(_mapController.camera);
                    _locateOnOpen();
                  },
                  onPositionChanged: (camera, _) => _reportViewport(camera),
                  onTap: (_, point) => _onMapTap(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'fuel_cost_and_maintenance_app',
                  ),
                  CircleLayer(circles: [
                    for (final report in _reports)
                      if (report.zoneRadiusM != null)
                        CircleMarker(
                          point: report.point,
                          radius: report.zoneRadiusM!.toDouble(),
                          useRadiusInMeter: true,
                          color: report.info.color.withOpacity(0.18),
                          borderColor: report.info.color.withOpacity(0.7),
                          borderStrokeWidth: 2,
                        ),
                  ]),
                  MarkerLayer(
                    markers: [
                      if (_user != null)
                        Marker(
                          point: _user!,
                          width: _s(MapIconSize.current.value.you),
                          height: _s(MapIconSize.current.value.you),
                          child: IgnorePointer(
                            child: Semantics(
                              label: 'You are here',
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x662563EB),
                                      blurRadius: 10,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (final place in _places)
                        Marker(
                          point: place.point,
                          width: _s(MapIconSize.current.value.pin),
                          height: _s(MapIconSize.current.value.pin),
                          child: GestureDetector(
                            onTap: (_adding || _reporting) ? null : () => _openPlace(place),
                            child: _Pin(
                              place: place,
                              selected: place.id == _selectedId,
                              iconSize: _s(MapIconSize.current.value.pinIcon),
                            ),
                          ),
                        ),
                      for (final report in _reports)
                        Marker(
                          point: report.point,
                          width: _s(MapIconSize.current.value.report),
                          height: _s(MapIconSize.current.value.report),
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
                                    color: Colors.white,
                                    size: _s(MapIconSize.current.value.reportIcon)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const RichAttributionWidget(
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
                  label: Text('${_inView.length} in view'),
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
  const _FetchMark(this.center, this.fetchRadiusM, this.key);
  final LatLng center;
  final double fetchRadiusM;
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
  const _Pin(
      {required this.place, required this.selected, required this.iconSize});
  final double iconSize;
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
          child: Icon(place.icon,
              color: Colors.white, size: iconSize),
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
    this.specializations = const [],
  });

  final MapApi api;
  final MapPlace place;
  final bool signedIn;
  final List<Specialization> specializations;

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
      final sent =
          await widget.api.saveReview(widget.place.id, _rating, _text.text.trim());
      if (!mounted) return;
      if (!sent) {
        setState(() => _notice = 'Saved on your phone. It will be sent when you are online.');
        return;
      }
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
              const SizedBox(height: 12),
              PhotoStrip(
                api: widget.api,
                purpose: 'place',
                targetId: place.id,
                signedIn: widget.signedIn,
                onChanged: () => _changed = true,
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
              if (place.specializations.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final slug in place.specializations)
                      Chip(
                        label: Text(widget.specializations
                            .firstWhere((s) => s.slug == slug,
                                orElse: () => Specialization(slug, slug))
                            .name),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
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
              if (place.categorySlug == 'fuel_station' && place.isApproved) ...[
                const SizedBox(height: 12),
                _FuelPrices(
                  api: widget.api,
                  place: place,
                  signedIn: widget.signedIn,
                  onReported: () => _changed = true,
                ),
              ],
              if (widget.signedIn && place.isApproved) ...[
                TextButton.icon(
                  onPressed: () => _suggestEdit(context),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Suggest an edit'),
                ),
                _FlagButton(api: widget.api, targetType: 'place', targetId: place.id),
              ],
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
                            CircleAvatar(
                              radius: 12,
                              backgroundImage: review.authorAvatar == null
                                  ? null
                                  : NetworkImage(review.authorAvatar!),
                              child: review.authorAvatar == null
                                  ? Text(
                                      _initials(review.author),
                                      style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 8),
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

  Future<void> _suggestEdit(BuildContext context) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _SuggestEditSheet(
        api: widget.api,
        place: widget.place,
        specializations: widget.specializations,
      ),
    );
    if (sent == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks! A moderator will review your suggestion.')),
      );
    }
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                maxLength: 30,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone (optional)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                maxLength: 255,
                decoration:
                    const InputDecoration(labelText: 'Address or landmark (optional)'),
              ),
              const SizedBox(height: 12),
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
          const SizedBox(height: 12),
          PhotoStrip(
            api: widget.api,
            purpose: 'report',
            targetId: r.id,
            signedIn: widget.signedIn,
          ),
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
  final List<XFile> _photos = [];
  XFile? _video;
  String _kind = 'accident';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 1800, imageQuality: 85);
    if (file != null && mounted) setState(() => _photos.add(file));
  }

  Future<void> _pickVideo() async {
    final file = await ImagePicker().pickVideo(
        source: ImageSource.camera, maxDuration: const Duration(seconds: VideoPrep.maxSeconds));
    if (file != null && mounted) setState(() => _video = file);
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.api.createReportWithId(
        kind: _kind,
        note: _note.text.trim(),
        lat: widget.point.latitude,
        lng: widget.point.longitude,
      );
      var failed = 0;
      if (result.id != null && !result.sent) {
        for (final photo in _photos) {
          await MediaOutbox.instance
              .enqueuePhoto('report', result.id!, await photo.readAsBytes());
        }
      } else if (result.id != null) {
        for (final photo in _photos) {
          try {
            await widget.api.uploadPicture(
                'report', result.id!, await photo.readAsBytes(), photo.name);
          } catch (_) {
            failed++;
          }
        }
      }
      if (failed > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '$failed picture${failed == 1 ? '' : 's'} could not be added. You can add them from the report.')));
      }
      if (_video != null && result.id != null) {
        try {
          final clip = await VideoPrep.prepare(_video!);
          await MediaOutbox.instance.enqueueVideo('report', result.id!, clip.bytes);
          if (result.sent) unawaited(MediaOutbox.instance.flush(widget.api.service));
        } on VideoPrepException catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
          }
        }
      }
      // false = saved on the device; the API already told the user, so no "posted" message.
      if (mounted) Navigator.pop(context, result.sent);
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
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (i, photo) in _photos.indexed)
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FutureBuilder<Uint8List>(
                      future: photo.readAsBytes(),
                      builder: (_, snap) => snap.hasData
                          ? Image.memory(snap.data!, width: 72, height: 72, fit: BoxFit.cover)
                          : const SizedBox(width: 72, height: 72),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: _saving ? null : () => setState(() => _photos.removeAt(i)),
                      child: const CircleAvatar(
                          radius: 10,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 14, color: Colors.white)),
                    ),
                  ),
                ]),
              if (_photos.length < 3)
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(_photos.isEmpty ? 'Add a photo' : 'Add another'),
                ),
              if (_video == null)
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickVideo,
                  icon: const Icon(Icons.videocam_outlined),
                  label: const Text('Add a video (20 s)'),
                )
              else
                InputChip(
                  avatar: const Icon(Icons.videocam, size: 18),
                  label: const Text('Video added'),
                  onDeleted: _saving ? null : () => setState(() => _video = null),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
              'Pictures help others trust the report. Reports disappear on their own after a while unless others confirm them.',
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


/* ── fuel prices ───────────────────────────────────────────── */

String _ago(DateTime? t) {
  if (t == null) return '';
  final hours = DateTime.now().difference(t).inHours;
  if (hours < 1) return 'just now';
  return hours < 24 ? '$hours h ago' : '${(hours / 24).round()} d ago';
}

String _ugx(int value) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

class _FuelPrices extends StatefulWidget {
  const _FuelPrices({
    required this.api,
    required this.place,
    required this.signedIn,
    required this.onReported,
  });

  final MapApi api;
  final MapPlace place;
  final bool signedIn;
  final VoidCallback onReported;

  @override
  State<_FuelPrices> createState() => _FuelPricesState();
}

class _FuelPricesState extends State<_FuelPrices> {
  final _price = TextEditingController();
  String _fuel = 'petrol';
  bool _open = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final value = int.tryParse(_price.text.trim());
    if (value == null) {
      setState(() => _error = 'Enter the price as a whole number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.reportFuelPrice(widget.place.id, _fuel, value);
      if (!mounted) return;
      widget.onReported();
      setState(() {
        _open = false;
        _notice = 'Thanks for the update! It will show once the list refreshes.';
        _price.clear();
      });
    } on MapApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final prices = widget.place.fuelPrices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fuel prices', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        if (prices.isEmpty)
          Text('No recent prices. Be the first to report one.',
              style: TextStyle(color: scheme.onSurfaceVariant))
        else
          for (final p in prices)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${p.label}  ·  UGX ${_ugx(p.priceUgx)} / L',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text('${p.reports} report${p.reports > 1 ? 's' : ''} · ${_ago(p.updatedAt)}',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
        if (widget.signedIn && !_open)
          TextButton(
            onPressed: () => setState(() {
              _open = true;
              _notice = null;
            }),
            child: const Text("Report today's price"),
          ),
        if (_open)
          Row(
            children: [
              DropdownButton<String>(
                value: _fuel,
                items: [
                  for (final (value, label) in fuelTypes)
                    DropdownMenuItem(value: value, child: Text(label)),
                ],
                onChanged: _busy ? null : (v) => setState(() => _fuel = v ?? _fuel),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'UGX per litre',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(_busy ? '…' : 'Send'),
              ),
            ],
          ),
        if (_notice != null)
          Text(_notice!, style: TextStyle(color: scheme.primary)),
        if (_error != null) Text(_error!, style: TextStyle(color: scheme.error)),
      ],
    );
  }
}

/* ── suggest an edit ───────────────────────────────────────── */

class _SuggestEditSheet extends StatefulWidget {
  const _SuggestEditSheet({
    required this.api,
    required this.place,
    required this.specializations,
  });

  final MapApi api;
  final MapPlace place;
  final List<Specialization> specializations;

  @override
  State<_SuggestEditSheet> createState() => _SuggestEditSheetState();
}

class _SuggestEditSheetState extends State<_SuggestEditSheet> {
  late final _name = TextEditingController(text: widget.place.name);
  late final _phone = TextEditingController(text: widget.place.phone);
  late final _whatsapp = TextEditingController(text: widget.place.whatsapp);
  late final _address = TextEditingController(text: widget.place.addressText);
  late final _description = TextEditingController(text: widget.place.description);
  final _note = TextEditingController();
  late final Set<String> _specs = {...widget.place.specializations};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _whatsapp, _address, _description, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final p = widget.place;
    // Send only what changed, so moderators see a clean diff.
    final changes = <String, dynamic>{};
    void diff(String key, TextEditingController c, String old) {
      if (c.text.trim() != old) changes[key] = c.text.trim();
    }

    diff('name', _name, p.name);
    diff('phone', _phone, p.phone);
    diff('whatsapp', _whatsapp, p.whatsapp);
    diff('address_text', _address, p.addressText);
    diff('description', _description, p.description);
    if (!(_specs.length == p.specializations.length &&
        _specs.containsAll(p.specializations))) {
      changes['specializations'] = _specs.toList()..sort();
    }
    if (changes.isEmpty) {
      setState(() => _error = 'Change something first.');
      return;
    }
    if (_note.text.trim().isNotEmpty) changes['note'] = _note.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.proposeEdit(p.id, changes);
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
            Text('Suggest an edit', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(controller: _name, maxLength: 150, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(controller: _phone, maxLength: 30, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
            const SizedBox(height: 12),
            TextField(controller: _whatsapp, maxLength: 30, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp')),
            const SizedBox(height: 12),
            TextField(controller: _address, maxLength: 255, decoration: const InputDecoration(labelText: 'Address or landmark')),
            const SizedBox(height: 12),
            TextField(controller: _description, maxLength: 2000, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            if (widget.place.categorySlug == 'mechanic' && widget.specializations.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Specialties', style: Theme.of(context).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: [
                  for (final sp in widget.specializations)
                    FilterChip(
                      label: Text(sp.name),
                      selected: _specs.contains(sp.slug),
                      onSelected: (on) => setState(() {
                        on ? _specs.add(sp.slug) : _specs.remove(sp.slug);
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            TextField(controller: _note, maxLength: 280, decoration: const InputDecoration(labelText: 'Why? (optional)')),
            if (_error != null) Text(_error!, style: TextStyle(color: scheme.error)),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(
                  onPressed: _saving ? null : _send,
                  child: Text(_saving ? 'Sending…' : 'Send suggestion'),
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


/// Up to two initials of a display name (for people without a profile picture).
String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}
