import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../domain/place.dart';
import '../domain/review.dart';
import '../domain/report.dart';
import '../domain/fuel_price.dart' as fuel_price;
import '../domain/specialization.dart' as sp_domain;
import '../domain/place_edit_proposal.dart' as place_edit_proposal;
import '../data/map_repository.dart';

/// Map view state
enum MapViewState { initial, loading, loaded, error }

/// Community map controller
class MapViewController extends ChangeNotifier {
  final MapRepository _repository;
  final String _currentUserId;

  MapViewController(this._repository, this._currentUserId);

  // ============================================================
  // STATE
  // ============================================================

  MapViewState _state = MapViewState.initial;
  String? _errorMessage;

  LatLng _mapCenter = const LatLng(0, 0);
  double _mapZoom = 13.0;
  double _searchRadiusKm = 10.0;

  final List<String> _selectedCategoryIds = [];
  final List<String> _selectedSpecializationIds = [];
  List<MapCategory> _categories = [];
  List<MapSpecialization> _allSpecializations = [];
  List<MapReportTypeConfig> _reportTypeConfigs = [];

  List<MapPlace> _places = [];
  List<MapReport> _reports = [];

  MapPlace? _selectedPlace;
  MapReport? _selectedReport;

  bool _showPlaces = true;
  bool _showReports = true;
  bool _showCategories = true;

  // Map packs
  List<sp_domain.MapPack> _packs = [];

  // ============================================================
  // GETTERS
  // ============================================================

  MapViewState get state => _state;
  String? get errorMessage => _errorMessage;

  LatLng get mapCenter => _mapCenter;
  double get mapZoom => _mapZoom;
  double get searchRadiusKm => _searchRadiusKm;

  List<String> get selectedCategoryIds => _selectedCategoryIds;
  List<String> get selectedSpecializationIds => _selectedSpecializationIds;
  List<MapCategory> get categories => _categories;
  List<MapSpecialization> get allSpecializations => _allSpecializations;
  List<MapReportTypeConfig> get reportTypeConfigs => _reportTypeConfigs;
  List<MapSpecialization> get filteredSpecializations => _allSpecializations
      .where((s) => _selectedCategoryIds.contains(s.categoryId))
      .toList();

  List<MapPlace> get places => _places;
  List<MapReport> get reports => _reports;

  MapPlace? get selectedPlace => _selectedPlace;
  MapReport? get selectedReport => _selectedReport;

  bool get showPlaces => _showPlaces;
  bool get showReports => _showReports;
  bool get showCategories => _showCategories;

  List<sp_domain.MapPack> get packs => _packs;

  String get currentUserId => _currentUserId;

  // ============================================================
  // INITIALIZATION
  // ============================================================

  Future<void> initialize() async {
    _setState(MapViewState.loading);
    try {
      await _loadReferenceData();
      _setState(MapViewState.loaded);
    } catch (e) {
      _setError('Failed to initialize: $e');
    }
  }

  Future<void> _loadReferenceData() async {
    _categories = await _repository.getCategories();
    _allSpecializations = await _repository.getAllSpecializations();
    _reportTypeConfigs = await _repository.getReportTypeConfigs();
    notifyListeners();
  }

  // ============================================================
  // MAP INTERACTIONS
  // ============================================================

  void setMapCenter(LatLng center) {
    _mapCenter = center;
    notifyListeners();
  }

  void setMapZoom(double zoom) {
    _mapZoom = zoom;
    notifyListeners();
  }

  void setSearchRadius(double radiusKm) {
    _searchRadiusKm = radiusKm.clamp(0.5, 50.0);
    notifyListeners();
  }

  Future<void> refreshPlaces({bool forceRefresh = false}) async {
    if (_selectedCategoryIds.isEmpty && _selectedSpecializationIds.isEmpty) {
      _places = [];
      notifyListeners();
      return;
    }

    _setState(MapViewState.loading);
    try {
      _places = await _repository.getPlacesNearby(
        _mapCenter.latitude,
        _mapCenter.longitude,
        _searchRadiusKm,
        categoryIds:
            _selectedCategoryIds.isNotEmpty ? _selectedCategoryIds : null,
        specializationIds: _selectedSpecializationIds.isNotEmpty
            ? _selectedSpecializationIds
            : null,
        forceRefresh: forceRefresh,
      );
      _setState(MapViewState.loaded);
    } catch (e) {
      _setError('Failed to load places: $e');
    }
  }

  Future<void> refreshReports({bool forceRefresh = false}) async {
    _setState(MapViewState.loading);
    try {
      final reportTypes = await _repository.getReportTypeConfigs();
      final typeKeys = reportTypes.map((t) => t.typeKey).toList();

      _reports = await _repository.getActiveReportsNearby(
        _mapCenter.latitude,
        _mapCenter.longitude,
        _searchRadiusKm,
        typeKeys: typeKeys.isNotEmpty ? typeKeys : null,
        forceRefresh: forceRefresh,
      );
      _setState(MapViewState.loaded);
    } catch (e) {
      _setError('Failed to load reports: $e');
    }
  }

  Future<void> refreshAll({bool forceRefresh = false}) async {
    await Future.wait([
      refreshPlaces(forceRefresh: forceRefresh),
      refreshReports(forceRefresh: forceRefresh),
    ]);
  }

  // ============================================================
  // FILTERS
  // ============================================================

  void toggleCategory(String categoryId) {
    if (_selectedCategoryIds.contains(categoryId)) {
      _selectedCategoryIds.remove(categoryId);
      // Also remove specializations from this category
      _selectedSpecializationIds.removeWhere((id) => _allSpecializations
          .any((s) => s.id == id && s.categoryId == categoryId));
    } else {
      _selectedCategoryIds.add(categoryId);
    }
    notifyListeners();
    refreshPlaces();
  }

  void toggleSpecialization(String specializationId) {
    if (_selectedSpecializationIds.contains(specializationId)) {
      _selectedSpecializationIds.remove(specializationId);
    } else {
      _selectedSpecializationIds.add(specializationId);
      // Auto-add parent category
      final spec =
          _allSpecializations.firstWhere((s) => s.id == specializationId);
      if (!_selectedCategoryIds.contains(spec.categoryId)) {
        _selectedCategoryIds.add(spec.categoryId);
      }
    }
    notifyListeners();
    refreshPlaces();
  }

  void clearFilters() {
    _selectedCategoryIds.clear();
    _selectedSpecializationIds.clear();
    notifyListeners();
    refreshPlaces();
  }

  void setShowPlaces(bool show) {
    _showPlaces = show;
    notifyListeners();
  }

  void setShowReports(bool show) {
    _showReports = show;
    notifyListeners();
  }

  void setShowCategories(bool show) {
    _showCategories = show;
    notifyListeners();
  }

  // ============================================================
  // PLACE SELECTION
  // ============================================================

  Future<void> selectPlace(String placeId) async {
    _selectedPlace =
        await _repository.getPlaceById(placeId, forceRefresh: true);
    _selectedReport = null;
    notifyListeners();
  }

  void clearSelectedPlace() {
    _selectedPlace = null;
    notifyListeners();
  }

  // ============================================================
  // REPORT SELECTION
  // ============================================================

  void selectReport(String reportId) {
    try {
      _selectedReport = _reports.firstWhere((r) => r.id == reportId);
    } catch (_) {
      _selectedReport = null;
    }
    _selectedPlace = null;
    notifyListeners();
  }

  void clearSelectedReport() {
    _selectedReport = null;
    notifyListeners();
  }

  // ============================================================
  // USER ACTIONS
  // ============================================================

  Future<MapPlace> suggestPlace(MapPlace place) async {
    return await _repository.suggestPlace(place);
  }

  Future<place_edit_proposal.MapPlaceEditProposal> proposePlaceEdit(
    String placeId,
    Map<String, dynamic> changes,
    String clientId,
  ) async {
    return await _repository.proposePlaceEdit(placeId, changes, clientId);
  }

  Future<MapReview> createReview(MapReview review) async {
    return await _repository.createReview(review);
  }

  Future<MapReview> updateReview(MapReview review) async {
    return await _repository.updateReview(review);
  }

  Future<void> voteReviewHelpful(String reviewId, bool helpful) async {
    await _repository.voteReviewHelpful(reviewId, _currentUserId, helpful);
    // Refresh to get updated count
    if (_selectedPlace != null) {
      _selectedPlace = _selectedPlace!.copyWith(
        serverUpdatedAt: DateTime.now(),
      ); // Trigger rebuild
    }
    notifyListeners();
  }

  Future<List<MapReview>> loadReviewsForPlace(
      String placeId, {
        ReviewStatus? status,
        int limit = 20,
        int offset = 0,
        bool forceRefresh = false,
      }) async {
    return await _repository.getReviewsForPlace(
      placeId,
      status: status,
      limit: limit,
      offset: offset,
      forceRefresh: forceRefresh,
    );
  }

  Future<int> getReviewHelpfulCount(String reviewId) async {
    return await _repository.getHelpfulCount(reviewId);
  }

  Future<bool> hasUserVotedReviewHelpful(String reviewId, String userId) async {
    return await _repository.hasUserVotedHelpful(reviewId, userId);
  }

  Future<List<fuel_price.MapFuelPriceReport>> loadPriceReportsForPlace(String placeId) async {
    return await _repository.getPriceReportsForPlace(placeId);
  }

  Future<fuel_price.MapFuelPriceReport> reportFuelPrice(fuel_price.MapFuelPriceReport report) async {
    return await _repository.reportFuelPrice(report);
  }

  Future<MapReport> createReport(MapReport report) async {
    final created = await _repository.createReport(report);
    _reports.add(created);
    notifyListeners();
    return created;
  }

  Future<void> voteReport(String reportId, ReportVoteValue value) async {
    await _repository.voteReport(reportId, value);
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index >= 0) {
      final report = _reports[index];
      final newConfirmations = value == ReportVoteValue.confirm
          ? report.confirmations + 1
          : report.confirmations;
      final newDismissals = value == ReportVoteValue.dismiss
          ? report.dismissals + 1
          : report.dismissals;
      final newStatus = newDismissals >= newConfirmations + 3
          ? ReportStatus.hidden
          : report.status;
      _reports[index] = report.copyWith(
        confirmations: newConfirmations,
        dismissals: newDismissals,
        status: newStatus,
      );
    }
    notifyListeners();
  }

  Future<void> flagContent({
    required sp_domain.FlagTargetType targetType,
    required String targetId,
    required sp_domain.FlagReason reason,
    required String note,
  }) async {
    await _repository.flagContent(
      targetType: targetType,
      targetId: targetId,
      reason: reason,
      note: note,
      flaggedBy: _currentUserId,
    );
  }

  // ============================================================
  // MAP PACKS
  // ============================================================

  Future<void> loadPacks() async {
    _setState(MapViewState.loading);
    try {
      _packs = await _repository.getAllPacks();
      _setState(MapViewState.loaded);
    } catch (e) {
      _setError('Failed to load packs: $e');
    }
  }

  Future<sp_domain.MapPack> createPack(String name, List<String> cells) async {
    _setState(MapViewState.loading);
    try {
      // Generate a unique ID for the pack
      final packId = 'pack_${DateTime.now().millisecondsSinceEpoch}';
      final pack = await _repository.downloadPack(packId, name, cells);
      _packs.add(pack);
      _setState(MapViewState.loaded);
      return pack;
    } catch (e) {
      _setError('Failed to create pack: $e');
      rethrow;
    }
  }

  Future<void> syncPack(String packId) async {
    _setState(MapViewState.loading);
    try {
      await _repository.syncPack(packId);
      final index = _packs.indexWhere((p) => p.id == packId);
      if (index >= 0) {
        final allPacks = await _repository.getAllPacks();
        final updatedPack = allPacks.firstWhere((e) => e.id == packId, orElse: () => _packs[index]);
        _packs[index] = updatedPack;
      }
      _setState(MapViewState.loaded);
    } catch (e) {
      _setError('Failed to sync pack: $e');
    }
  }

  Future<void> deletePack(String packId) async {
    try {
      await _repository.deletePack(packId);
      _packs.removeWhere((p) => p.id == packId);
      notifyListeners();
    } catch (e) {
      _setError('Failed to delete pack: $e');
    }
  }

  // ============================================================
  // OUTBOX SYNC
  // ============================================================

  Future<void> syncOutbox() async {
    await _repository.syncOutbox();
  }

  // ============================================================
  // HELPERS
  // ============================================================

  void _setState(MapViewState state) {
    _state = state;
    if (state != MapViewState.error) {
      _errorMessage = null;
    }
    notifyListeners();
  }

  void _setError(String message) {
    _state = MapViewState.error;
    _errorMessage = message;
    notifyListeners();
  }

  void clearErrorMessage() {
    _errorMessage = null;
    if (_state == MapViewState.error) {
      _state = MapViewState.loaded;
    }
    notifyListeners();
  }
}
