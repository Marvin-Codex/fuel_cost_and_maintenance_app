import 'package:collection/collection.dart';

import '../domain/place.dart';
import '../domain/review.dart';
import '../domain/report.dart';
import '../domain/fuel_price.dart' as fuel_price;
import '../domain/specialization.dart';
import 'map_dao.dart';
import 'api_client.dart';

/// Repository for community map data
/// Handles offline-first access with API sync
class MapRepository {
  final MapDao _dao;
  final MapApiClient _api;

  MapRepository(this._dao, this._api);

  void dispose() {
    // No resources to dispose currently
  }

  // ============================================================
  // CATEGORIES
  // ============================================================

  Future<List<MapCategory>> getCategories({bool forceRefresh = false}) async {
    final local = await _dao.getAllCategories();
    if (!forceRefresh && local.isNotEmpty) return local;

    try {
      final remote = await _api.getCategories();
      await _dao.upsertCategories(remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  // ============================================================
  // SPECIALIZATIONS
  // ============================================================

  Future<List<MapSpecialization>> getSpecializationsForCategory(
      String categoryId) async {
    final local = await _dao.getSpecializationsByCategory(categoryId);
    if (local.isNotEmpty) return local;

    try {
      final remote = await _api.getSpecializations(categoryId);
      await _dao.upsertSpecializations(remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  Future<List<MapSpecialization>> getAllSpecializations() async {
    final local = await _dao.getAllActiveSpecializations();
    if (local.isNotEmpty) return local;

    try {
      final remote = await _api.getAllSpecializations();
      await _dao.upsertSpecializations(remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  // ============================================================
  // PLACES
  // ============================================================

  Future<List<MapPlace>> getPlacesNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? categoryIds,
    List<String>? specializationIds,
    bool forceRefresh = false,
  }) async {
    // Always try local first
    final local = await _dao.getPlacesNearby(lat, lng, radiusKm,
        categoryIds: categoryIds, specializationIds: specializationIds);

    if (!forceRefresh && local.isNotEmpty) return local;

    try {
      final remote = await _api.getPlacesNearby(lat, lng, radiusKm,
          categoryIds: categoryIds, specializationIds: specializationIds);
      // Upsert all remote places
      for (final place in remote) {
        await _dao.upsertPlace(place);
      }
      return remote;
    } catch (_) {
      return local;
    }
  }

  Future<MapPlace?> getPlaceById(String id, {bool forceRefresh = false}) async {
    final local = await _dao.getPlaceById(id);
    if (!forceRefresh && local != null) return local;

    try {
      final remote = await _api.getPlaceById(id);
      if (remote != null) {
        await _dao.upsertPlace(remote);
        return remote;
      }
      return local;
    } catch (_) {
      return local;
    }
  }

  Future<List<MapPlace>> getUserPendingPlaces(String userId) async {
    return await _dao.getUserPendingPlaces(userId);
  }

  Future<MapPlace> suggestPlace(MapPlace place) async {
    // Queue in outbox for offline support
    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.placeSuggest,
      payload: place.toJson(),
      clientId: place.id,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.suggestPlace(place);
      await _dao.upsertPlace(remote);
      await _updateOutboxStatus(place.id, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(place.id, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  Future<MapPlaceEditProposal> proposePlaceEdit(
    String placeId,
    Map<String, dynamic> changes,
    String clientId,
  ) async {
    final proposal = MapPlaceEditProposal(
      id: clientId,
      placeId: placeId,
      proposedBy: '', // Will be filled by server
      changes: changes,
      status: 'pending',
      clientId: clientId,
      serverUpdatedAt: DateTime.now(),
    );

    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.placeProposal,
      payload: proposal.toJson(),
      clientId: clientId,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.proposePlaceEdit(placeId, changes, clientId);
      await _dao.upsertProposal(remote);
      await _updateOutboxStatus(clientId, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(clientId, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  // ============================================================
  // REVIEWS
  // ============================================================

  Future<List<MapReview>> getReviewsForPlace(
    String placeId, {
    ReviewStatus? status,
    int limit = 20,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    final local = await _dao.getReviewsForPlace(placeId,
        status: status, limit: limit, offset: offset);

    if (!forceRefresh && local.isNotEmpty) return local;

    try {
      final remote = await _api.getReviewsForPlace(placeId,
          status: status, limit: limit, offset: offset);
      for (final review in remote) {
        await _dao.upsertReview(review);
      }
      return remote;
    } catch (_) {
      return local;
    }
  }

  Future<MapReview?> getUserReviewForPlace(
      String userId, String placeId) async {
    return await _dao.getUserReviewForPlace(userId, placeId);
  }

  Future<MapReview> createReview(MapReview review) async {
    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.reviewCreate,
      payload: review.toJson(),
      clientId: review.clientId,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.createReview(review);
      await _dao.upsertReview(remote);
      await _updateOutboxStatus(review.clientId, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(review.clientId, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  Future<MapReview> updateReview(MapReview review) async {
    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.reviewUpdate,
      payload: review.toJson(),
      clientId: review.id,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.updateReview(review);
      await _dao.upsertReview(remote);
      await _updateOutboxStatus(review.id, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(review.id, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  Future<void> voteReviewHelpful(
      String reviewId, String userId, bool helpful) async {
    final vote =
        MapReviewVote(reviewId: reviewId, userId: userId, helpful: helpful);
    await _dao.upsertReviewVote(vote);

    try {
      await _api.voteReviewHelpful(reviewId, helpful);
    } catch (_) {
      // Vote is optimistically applied; sync will reconcile
    }
  }

  Future<int> getHelpfulCount(String reviewId) async {
    return await _dao.getHelpfulCount(reviewId);
  }

  Future<bool> hasUserVotedHelpful(String reviewId, String userId) async {
    final vote = await _dao.getReviewVote(reviewId, userId);
    return vote?.helpful ?? false;
  }

  // ============================================================
  // FUEL PRICES
  // ============================================================

  Future<List<fuel_price.MapFuelPriceReport>> getPriceReportsForPlace(
      String placeId) async {
    final local = await _dao.getPriceReportsForPlace(placeId);
    if (local.isNotEmpty) return local;

    try {
      final remote = await _api.getPriceReportsForPlace(placeId);
      for (final report in remote) {
        await _dao.upsertPriceReport(report);
      }
      return remote;
    } catch (_) {
      return local;
    }
  }

  Future<fuel_price.MapFuelPriceReport> reportFuelPrice(fuel_price.MapFuelPriceReport report) async {
    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.priceReport,
      payload: report.toJson(),
      clientId: report.clientId,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.reportFuelPrice(report);
      await _dao.upsertPriceReport(remote);
      await _updateOutboxStatus(report.clientId, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(report.clientId, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  // ============================================================
  // REPORTS
  // ============================================================

  Future<List<MapReport>> getActiveReportsNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? typeKeys,
    bool forceRefresh = false,
  }) async {
    final local = await _dao.getActiveReportsNearby(lat, lng, radiusKm,
        typeKeys: typeKeys);

    if (!forceRefresh && local.isNotEmpty) return local;

    try {
      final remote = await _api.getActiveReportsNearby(lat, lng, radiusKm,
          typeKeys: typeKeys);
      for (final report in remote) {
        await _dao.upsertReport(report);
      }
      return remote;
    } catch (_) {
      return local;
    }
  }

  Future<MapReport?> getReportById(String id) async {
    final local = await _dao.getReportById(id);
    if (local != null) return local;

    try {
      final remote = await _api.getReportById(id);
      if (remote != null) {
        await _dao.upsertReport(remote);
        return remote;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<MapReport> createReport(MapReport report) async {
    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.reportCreate,
      payload: report.toJson(),
      clientId: report.id,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.createReport(report);
      await _dao.upsertReport(remote);
      await _updateOutboxStatus(report.id, OutboxStatus.accepted);
      return remote;
    } catch (e) {
      await _updateOutboxStatus(report.id, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  Future<void> voteReport(String reportId, ReportVoteValue value) async {
    final vote = MapReportVote(reportId: reportId, userId: '', value: value);
    await _dao.upsertReportVote(vote);

    try {
      await _api.voteReport(reportId, value);
    } catch (_) {
      // Optimistic update; sync will reconcile
    }
  }

  Future<List<MapReportTypeConfig>> getReportTypeConfigs() async {
    final local = await _dao.getAllReportTypeConfigs();
    if (local.isNotEmpty) return local;

    try {
      final remote = await _api.getReportTypeConfigs();
      await _dao.upsertReportTypeConfigs(remote);
      return remote;
    } catch (_) {
      return local;
    }
  }

  // ============================================================
  // FLAGS
  // ============================================================

  Future<void> flagContent({
    required FlagTargetType targetType,
    required String targetId,
    required FlagReason reason,
    required String note,
    required String flaggedBy,
  }) async {
    final flag = MapFlag(
      id: '', // Server generates
      targetType: targetType,
      targetId: targetId,
      reason: reason,
      note: note,
      flaggedBy: flaggedBy,
      createdAt: DateTime.now(),
      status: FlagStatus.open,
    );

    await _dao.insertOutbox(MapOutboxRecord(
      type: OutboxType.flagCreate,
      payload: flag.toJson(),
      clientId: flag.id,
      status: OutboxStatus.pending,
      createdAt: DateTime.now(),
    ));

    try {
      final remote = await _api.flagContent(
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        note: note,
      );
      await _dao.upsertFlag(remote);
      await _updateOutboxStatus(flag.id, OutboxStatus.accepted);
    } catch (e) {
      await _updateOutboxStatus(flag.id, OutboxStatus.rejected,
          rejectCode: e.toString());
      rethrow;
    }
  }

  // ============================================================
  // MAP PACKS
  // ============================================================

  Future<List<MapPack>> getAllPacks() async {
    return await _dao.getAllPacks();
  }

  Future<MapPack> downloadPack(
      String packId, String name, List<String> cells) async {
    // Fetch data for these cells
    final places = await _api.getPlacesForCells(cells);
    final reports = await _api.getReportsForCells(cells);

    // Store in database
    for (final place in places) {
      await _dao.upsertPlace(place);
    }
    for (final report in reports) {
      await _dao.upsertReport(report);
    }

    // Create pack record - estimate size from serialized row counts
    final sizeBytes = places.fold<int>(
          0,
          (sum, p) => sum + p.toJson().toString().length,
        ) +
        reports.fold<int>(
          0,
          (sum, r) => sum + r.toJson().toString().length,
        );

    // Create pack record
    final pack = MapPack(
      id: packId,
      name: name,
      cells: cells,
      cellCount: cells.length,
      downloadedAt: DateTime.now(),
      sizeBytes: sizeBytes.toDouble(),
    );

    await _dao.upsertPack(pack);
    return pack;
  }

  Future<void> syncPack(String packId) async {
    final pack = await _dao.getPackById(packId);
    if (pack == null) return;

    // Fetch updates since last sync
    final since = pack.lastSyncedAt ?? pack.downloadedAt;
    final places = await _api.getPlacesForCellsSince(pack.cells, since);
    final reports = await _api.getReportsForCellsSince(pack.cells, since);

    for (final place in places) {
      await _dao.upsertPlace(place);
    }
    for (final report in reports) {
      await _dao.upsertReport(report);
    }

    // Update pack
    await _dao.upsertPack(pack.copyWith(lastSyncedAt: DateTime.now()));
  }

  Future<void> deletePack(String packId) async {
    await _dao.deletePack(packId);
  }

  // ============================================================
  // USER TRUST
  // ============================================================

  Future<MapUserTrust?> getUserTrust(String userId) async {
    return await _dao.getUserTrust(userId);
  }

  // ============================================================
  // OUTBOX SYNC
  // ============================================================

  Future<void> syncOutbox() async {
    final pending = await _dao.getPendingOutbox(limit: 50);
    for (final record in pending) {
      try {
        await _processOutboxRecord(record);
        await _dao.updateOutboxStatus(record.id!, OutboxStatus.accepted);
      } catch (e) {
        await _dao.updateOutboxStatus(record.id!, OutboxStatus.rejected,
            rejectCode: e.toString());
      }
    }
  }

  Future<void> _processOutboxRecord(MapOutboxRecord record) async {
    switch (record.type) {
      case OutboxType.placeSuggest:
        await _api.suggestPlace(MapPlace.fromJson(record.payload));
        break;
      case OutboxType.placeProposal:
        await _api.proposePlaceEdit(
          record.payload['place'] as String,
          record.payload['changes'] as Map<String, dynamic>,
          record.clientId,
        );
        break;
      case OutboxType.reviewCreate:
        await _api.createReview(MapReview.fromJson(record.payload));
        break;
      case OutboxType.reviewUpdate:
        await _api.updateReview(MapReview.fromJson(record.payload));
        break;
      case OutboxType.priceReport:
        await _api.reportFuelPrice(
            fuel_price.MapFuelPriceReport.fromJson(record.payload));
        break;
      case OutboxType.reportCreate:
        await _api.createReport(MapReport.fromJson(record.payload));
        break;
      case OutboxType.reportVote:
        await _api.voteReport(
          record.payload['report'] as String,
          ReportVoteValue.values.byName(record.payload['value'] as String),
        );
        break;
      case OutboxType.flagCreate:
        await _api.flagContent(
          targetType: FlagTargetType.values
              .byName(record.payload['target_type'] as String),
          targetId: record.payload['target_id'] as String,
          reason: FlagReason.values.byName(record.payload['reason'] as String),
          note: record.payload['note'] as String,
        );
        break;
    }
  }

  Future<void> _updateOutboxStatus(String clientId, OutboxStatus status,
      {String? rejectCode}) async {
    // Find and update by clientId (simplified - in practice would need proper lookup)
    final pending = await _dao.getPendingOutbox(limit: 100);
    final record = pending.where((r) => r.clientId == clientId).firstOrNull;
    if (record != null && record.id != null) {
      await _dao.updateOutboxStatus(record.id!, status, rejectCode: rejectCode);
    }
  }
}
