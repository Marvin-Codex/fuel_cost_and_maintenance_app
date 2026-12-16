import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:latlong2/latlong.dart';

import '../../../database/app_database.dart' as db;
import '../domain/place.dart';
import '../domain/report.dart';
import '../domain/review.dart';
import '../domain/fuel_price.dart' as fuel_price;
import '../domain/specialization.dart';

part 'map_dao.g.dart';

@DriftAccessor(tables: [
  db.MapCategories,
  db.MapSpecializations,
  db.MapPlaces,
  db.MapPlaceSpecializations,
  db.MapReviews,
  db.MapReviewVotes,
  db.MapFuelPriceReports,
  db.MapPlaceEditProposals,
  db.MapReports,
  db.MapReportVotes,
  db.MapFlags,
  db.MapModerationActions,
  db.MapUserTrust,
  db.MapReportTypeConfigs,
  db.MapPacks,
  db.MapOutbox,
])
class MapDao extends DatabaseAccessor<db.AppDatabase> with _$MapDaoMixin {
  MapDao(super.db);

  // ============================================================
  // CATEGORIES
  // ============================================================

  Future<List<MapCategory>> getAllCategories() async {
    final rows = await (select(mapCategories)
          ..where(mapCategories.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(mapCategories.sortOrder)]))
        .get();
    return rows
        .map((row) => _mapCategoryFromRow(row))
        .toList();
  }

  Future<MapCategory?> getCategoryById(String id) async {
    final row = await (select(mapCategories)..where(mapCategories.id.equals(id)))
        .getSingleOrNull();
    return row != null ? _mapCategoryFromRow(row) : null;
  }

  Future<void> upsertCategories(List<MapCategory> categories) async {
    await batch((batch) {
      for (final cat in categories) {
        batch.insert(
          mapCategories,
          db.MapCategoriesCompanion.insert(
            id: cat.id,
            name: cat.name,
            icon: cat.icon,
            color: cat.color,
            attributeSchema: Value(jsonEncode(cat.attributeSchema)),
            isActive: Value(cat.isActive),
            sortOrder: Value(cat.sortOrder),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  // ============================================================
  // SPECIALIZATIONS
  // ============================================================

  Future<List<MapSpecialization>> getSpecializationsByCategory(
      String categoryId) async {
    final rows = await (select(mapSpecializations)
          ..where(
              mapSpecializations.categoryId.equals(categoryId) & mapSpecializations.isActive.equals(true)))
        .get();
    return rows
        .map((row) => _mapSpecializationFromRow(row))
        .toList();
  }

  Future<List<MapSpecialization>> getAllActiveSpecializations() async {
    final rows = await (select(mapSpecializations)
          ..where(mapSpecializations.isActive.equals(true)))
        .get();
    return rows
        .map((row) => _mapSpecializationFromRow(row))
        .toList();
  }

  Future<void> upsertSpecializations(
      List<MapSpecialization> specializations) async {
    await batch((batch) {
      for (final spec in specializations) {
        batch.insert(
          mapSpecializations,
          db.MapSpecializationsCompanion.insert(
            id: spec.id,
            categoryId: spec.categoryId,
            name: spec.name,
            description: Value(spec.description),
            isActive: Value(spec.isActive),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  // ============================================================
  // PLACES
  // ============================================================

  Future<List<MapPlace>> getPlacesByCategory(String categoryId,
      {double? lat, double? lng, double? radiusKm}) async {
    final query = select(mapPlaces)
      ..where(mapPlaces.categoryId.equals(categoryId) &
          mapPlaces.status.equals(PlaceStatus.approved.name));

    final rows = await query.get();
    var places =
        rows.map((row) => _mapPlaceFromRow(row)).toList();

    if (lat != null && lng != null && radiusKm != null) {
      places = places
          .map((p) => p.copyWith(
              distance: _haversineDistance(
                  lat, lng, p.location.latitude, p.location.longitude)))
          .where((p) => (p.distance ?? double.infinity) <= radiusKm)
          .toList()
        ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
    }

    return places;
  }

  Future<List<MapPlace>> getPlacesNearby(
      double lat, double lng, double radiusKm,
      {List<String>? categoryIds, List<String>? specializationIds}) async {
    final latDelta = radiusKm / 111.0;
    final lngDelta =
        radiusKm / (111.0 * math.cos(_deg2rad(lat.abs().clamp(0.1, 89.9))));

    var query = select(mapPlaces)
      ..where(mapPlaces.latitude.isBetweenValues(lat - latDelta, lat + latDelta) &
          mapPlaces.longitude.isBetweenValues(lng - lngDelta, lng + lngDelta) &
          mapPlaces.status.equals(PlaceStatus.approved.name));

    if (categoryIds != null && categoryIds.isNotEmpty) {
      query = query..where(mapPlaces.categoryId.isIn(categoryIds));
    }

    final rows = await query.get();
    var places = rows
        .map((row) => _mapPlaceFromRow(row))
        .map((p) => p.copyWith(
            distance: _haversineDistance(
                lat, lng, p.location.latitude, p.location.longitude)))
        .where((p) => (p.distance ?? double.infinity) <= radiusKm)
        .toList()
      ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));

    if (specializationIds != null && specializationIds.isNotEmpty) {
      final placeIdsWithSpecs = await (select(mapPlaceSpecializations)
            ..where(mapPlaceSpecializations.specializationId.isIn(specializationIds)))
          .get();
      final allowedPlaceIds = placeIdsWithSpecs.map((r) => r.placeId).toSet();
      places = places.where((p) => allowedPlaceIds.contains(p.id)).toList();
    }

    return places;
  }

  Future<MapPlace?> getPlaceById(String id) async {
    final row = await (select(mapPlaces)..where(mapPlaces.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    final place = _mapPlaceFromRow(row);
    final specs = await getSpecializationsForPlace(id);
    return place.copyWith(specializations: specs);
  }

  Future<List<MapPlace>> getPlacesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await (select(mapPlaces)..where(mapPlaces.id.isIn(ids))).get();
    return rows.map((row) => _mapPlaceFromRow(row)).toList();
  }

  Future<List<MapPlace>> getUserPendingPlaces(String userId) async {
    final rows = await (select(mapPlaces)
          ..where(mapPlaces.createdBy.equals(userId) &
              mapPlaces.status.equals(PlaceStatus.pending.name)))
        .get();
    return rows.map((row) => _mapPlaceFromRow(row)).toList();
  }

  Future<void> upsertPlace(MapPlace place) async {
    await into(mapPlaces).insert(
      db.MapPlacesCompanion.insert(
        id: place.id,
        categoryId: place.category.id,
        name: place.name,
        description: Value(place.description),
        latitude: place.location.latitude,
        longitude: place.location.longitude,
        addressText: Value(place.addressText),
        phone: Value(place.phone),
        whatsapp: Value(place.whatsapp),
        email: Value(place.email),
        hours: Value(jsonEncode(place.hours)),
        attributes: Value(jsonEncode(place.attributes)),
        source: place.source.name,
        externalId: Value(place.externalId),
        status: place.status.name,
        verified: Value(place.verified),
        ratingAvg: Value(place.ratingAvg),
        ratingCount: Value(place.ratingCount),
        createdBy: Value(place.createdBy),
        serverUpdatedAt: place.serverUpdatedAt,
        deletedAt: Value(place.deletedAt),
        geohash: Value(place.geohash),
      ),
      mode: InsertMode.insertOrReplace,
    );

    await batch((batch) {
      batch.deleteWhere(
          mapPlaceSpecializations, mapPlaceSpecializations.placeId.equals(place.id));
      for (final spec in place.specializations) {
        batch.insert(
          mapPlaceSpecializations,
          db.MapPlaceSpecializationsCompanion.insert(
            placeId: place.id,
            specializationCategoryId: spec.categoryId,
            specializationId: spec.id,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> deletePlace(String id) async {
    await (delete(mapPlaces)..where(mapPlaces.id.equals(id))).go();
  }

  Future<List<MapSpecialization>> getSpecializationsForPlace(
      String placeId) async {
    final rows = await (select(mapPlaceSpecializations)
          ..where(mapPlaceSpecializations.placeId.equals(placeId)))
        .get();

    final specIds = rows.map((r) => r.specializationId).toList();
    if (specIds.isEmpty) return [];

    final specs = await (select(mapSpecializations)
          ..where(mapSpecializations.id.isIn(specIds)))
        .get();
    return specs
        .map((row) => _mapSpecializationFromRow(row))
        .toList();
  }

  // ============================================================
  // REVIEWS
  // ============================================================

  Future<List<MapReview>> getReviewsForPlace(String placeId,
      {ReviewStatus? status, int limit = 20, int offset = 0}) async {
    var query = select(mapReviews)
      ..where(mapReviews.placeId.equals(placeId))
      ..orderBy([(t) => OrderingTerm.desc(mapReviews.createdAt)])
      ..limit(limit, offset: offset);

    if (status != null) {
      query = query..where(mapReviews.status.equals(status.name));
    }

    final rows = await query.get();
    return rows.map((row) => _mapReviewFromRow(row)).toList();
  }

  Future<MapReview?> getReviewById(String id) async {
    final row = await (select(mapReviews)..where(mapReviews.id.equals(id)))
        .getSingleOrNull();
    return row != null ? _mapReviewFromRow(row) : null;
  }

  Future<MapReview?> getUserReviewForPlace(
      String userId, String placeId) async {
    final row = await (select(mapReviews)
          ..where(mapReviews.userId.equals(userId) & mapReviews.placeId.equals(placeId)))
        .getSingleOrNull();
    return row != null ? _mapReviewFromRow(row) : null;
  }

  Future<void> upsertReview(MapReview review) async {
    await into(mapReviews).insert(
      db.MapReviewsCompanion.insert(
        id: review.id,
        placeId: review.placeId,
        userId: review.userId,
        rating: review.rating,
        reviewText: Value(review.reviewText),
        visitedVerified: Value(review.visitedVerified),
        status: review.status.name,
        clientId: review.clientId,
        createdAt: review.createdAt,
        editedAt: Value(review.editedAt),
        serverUpdatedAt: review.serverUpdatedAt,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<void> deleteReview(String id) async {
    await (delete(mapReviews)..where(mapReviews.id.equals(id))).go();
  }

  // ============================================================
  // REVIEW VOTES
  // ============================================================

  Future<MapReviewVote?> getReviewVote(String reviewId, String userId) async {
    final row = await (select(mapReviewVotes)
          ..where(mapReviewVotes.reviewId.equals(reviewId) & mapReviewVotes.userId.equals(userId)))
        .getSingleOrNull();
    return row != null ? _mapReviewVoteFromRow(row) : null;
  }

  Future<int> getHelpfulCount(String reviewId) async {
    return (select(mapReviewVotes)
          ..where(mapReviewVotes.reviewId.equals(reviewId) & mapReviewVotes.helpful.equals(true)))
        .get()
        .then((rows) => rows.length);
  }

  Future<void> upsertReviewVote(MapReviewVote vote) async {
    await into(mapReviewVotes).insert(
      db.MapReviewVotesCompanion.insert(
        reviewId: vote.reviewId,
        userId: vote.userId,
        helpful: vote.helpful,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // FUEL PRICE REPORTS
  // ============================================================

  Future<List<fuel_price.MapFuelPriceReport>> getPriceReportsForPlace(String placeId,
      {int limit = 10}) async {
    final rows = await (select(mapFuelPriceReports)
          ..where(mapFuelPriceReports.placeId.equals(placeId))
          ..orderBy([(t) => OrderingTerm.desc(mapFuelPriceReports.reportedAt)])
          ..limit(limit))
        .get();
    return rows
        .map((row) => _mapFuelPriceReportFromRow(row))
        .toList();
  }

  Future<void> upsertPriceReport(fuel_price.MapFuelPriceReport report) async {
    await into(mapFuelPriceReports).insert(
      db.MapFuelPriceReportsCompanion.insert(
        id: report.id,
        placeId: report.placeId,
        fuelType: report.fuelType,
        price: report.price,
        currency: Value(report.currency),
        reportedBy: report.reportedBy,
        reportedAt: report.reportedAt,
        clientId: report.clientId,
        serverUpdatedAt: report.serverUpdatedAt,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // PLACE EDIT PROPOSALS
  // ============================================================

  Future<List<MapPlaceEditProposal>> getProposalsForPlace(
      String placeId) async {
    final rows = await (select(mapPlaceEditProposals)
          ..where(mapPlaceEditProposals.placeId.equals(placeId))
          ..orderBy([(t) => OrderingTerm.desc(mapPlaceEditProposals.serverUpdatedAt)]))
        .get();
    return rows
        .map((row) =>
            _mapPlaceEditProposalFromRow(row))
        .toList();
  }

  Future<void> upsertProposal(MapPlaceEditProposal proposal) async {
    await into(mapPlaceEditProposals).insert(
      db.MapPlaceEditProposalsCompanion.insert(
        id: proposal.id,
        placeId: proposal.placeId,
        proposedBy: proposal.proposedBy,
        changes: jsonEncode(proposal.changes),
        status: proposal.status,
        reviewedBy: Value(proposal.reviewedBy),
        reviewedAt: Value(proposal.reviewedAt),
        reason: Value(proposal.reason),
        clientId: proposal.clientId,
        serverUpdatedAt: proposal.serverUpdatedAt,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // REPORTS
  // ============================================================

  Future<List<MapReport>> getActiveReportsNearby(
      double lat, double lng, double radiusKm,
      {List<String>? typeKeys}) async {
    final latDelta = radiusKm / 111.0;
    final lngDelta =
        radiusKm / (111.0 * math.cos(_deg2rad(lat.abs().clamp(0.1, 89.9))));

    var query = select(mapReports)
      ..where(mapReports.latitude.isBetweenValues(lat - latDelta, lat + latDelta) &
          mapReports.longitude.isBetweenValues(lng - lngDelta, lng + lngDelta) &
          mapReports.status.equals(ReportStatus.active.name) &
          mapReports.expiresAt.isBiggerThan(Variable(DateTime.now())));

    if (typeKeys != null && typeKeys.isNotEmpty) {
      query = query..where(mapReports.type.isIn(typeKeys));
    }

    final rows = await query.get();
    final reports = rows
        .map((row) => _mapReportFromRow(row))
        .map((r) => r.copyWith(
            distance: _haversineDistance(
                lat, lng, r.location.latitude, r.location.longitude)))
        .where((r) =>
            (r.distance ?? double.infinity) <= radiusKm + r.radiusM / 1000.0)
        .toList()
      ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));

    return reports;
  }

  Future<MapReport?> getReportById(String id) async {
    final row = await (select(mapReports)..where(mapReports.id.equals(id)))
        .getSingleOrNull();
    return row != null ? _mapReportFromRow(row) : null;
  }

  Future<void> upsertReport(MapReport report) async {
    await into(mapReports).insert(
      db.MapReportsCompanion.insert(
        id: report.id,
        type: report.type.name,
        latitude: report.location.latitude,
        longitude: report.location.longitude,
        radiusM: Value(report.radiusM),
        note: Value(report.note),
        severity: Value(report.severity),
        createdBy: Value(report.createdBy),
        source: report.source.name,
        createdAt: report.createdAt,
        expiresAt: report.expiresAt,
        confirmations: Value(report.confirmations),
        dismissals: Value(report.dismissals),
        status: report.status.name,
        serverUpdatedAt: report.serverUpdatedAt,
        geohash: Value(report.geohash),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // REPORT VOTES
  // ============================================================

  Future<MapReportVote?> getReportVote(String reportId, String userId) async {
    final row = await (select(mapReportVotes)
          ..where(mapReportVotes.reportId.equals(reportId) & mapReportVotes.userId.equals(userId)))
        .getSingleOrNull();
    return row != null ? _mapReportVoteFromRow(row) : null;
  }

  Future<void> upsertReportVote(MapReportVote vote) async {
    await into(mapReportVotes).insert(
      db.MapReportVotesCompanion.insert(
        reportId: vote.reportId,
        userId: vote.userId,
        value: vote.value.name,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // FLAGS
  // ============================================================

  Future<void> upsertFlag(MapFlag flag) async {
    await into(mapFlags).insert(
      db.MapFlagsCompanion.insert(
        id: flag.id,
        targetType: flag.targetType.name,
        targetId: flag.targetId,
        reason: flag.reason.name,
        note: Value(flag.note),
        flaggedBy: flag.flaggedBy,
        createdAt: flag.createdAt,
        status: flag.status.name,
        handledBy: Value(flag.handledBy),
        handledAt: Value(flag.handledAt),
        resolutionNote: Value(flag.resolutionNote),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<List<MapFlag>> getFlagsForTarget(
      FlagTargetType targetType, String targetId) async {
    final rows = await (select(mapFlags)
          ..where(mapFlags.targetType.equals(targetType.name) &
              mapFlags.targetId.equals(targetId)))
        .get();
    return rows.map((row) => _mapFlagFromRow(row)).toList();
  }

  // ============================================================
  // MODERATION ACTIONS
  // ============================================================

  Future<void> insertModerationAction(MapModerationAction action) async {
    await into(mapModerationActions)
        .insert(db.MapModerationActionsCompanion.insert(
      actor: action.actor,
      action: action.action.name,
      targetType: action.targetType,
      targetId: action.targetId,
      before: Value(jsonEncode(action.before)),
      after: Value(jsonEncode(action.after)),
      reason: Value(action.reason),
      createdAt: action.createdAt,
    ));
  }

  // ============================================================
  // USER TRUST
  // ============================================================

  Future<MapUserTrust?> getUserTrust(String userId) async {
    final row = await (select(mapUserTrust)
          ..where(mapUserTrust.userId.equals(userId)))
        .getSingleOrNull();
    return row != null
        ? _mapUserTrustFromRow(row)
        : null;
  }

  Future<void> upsertUserTrust(MapUserTrust trust) async {
    await into(mapUserTrust).insert(
      db.MapUserTrustCompanion.insert(
        userId: trust.userId,
        level: Value(trust.level.index),
        approvedCount: Value(trust.approvedCount),
        rejectedCount: Value(trust.rejectedCount),
        upheldFlagsCount: Value(trust.upheldFlagsCount),
        suspendedUntil: Value(trust.suspendedUntil),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // REPORT TYPE CONFIGS
  // ============================================================

  Future<List<MapReportTypeConfig>> getAllReportTypeConfigs() async {
    final rows = await select(mapReportTypeConfigs).get();
    return rows
        .map(
            (row) => _mapReportTypeConfigFromRow(row))
        .toList();
  }

  Future<void> upsertReportTypeConfigs(
      List<MapReportTypeConfig> configs) async {
    await batch((batch) {
      for (final config in configs) {
        batch.insert(
          mapReportTypeConfigs,
          db.MapReportTypeConfigsCompanion.insert(
            typeKey: config.typeKey,
            name: config.name,
            defaultTtlHours: config.defaultTtlHours,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  // ============================================================
  // MAP PACKS
  // ============================================================

  Future<List<MapPack>> getAllPacks() async {
    final rows = await select(mapPacks).get();
    return rows.map((row) => _mapPackFromRow(row)).toList();
  }

  Future<MapPack?> getPackById(String id) async {
    final row = await (select(mapPacks)..where(mapPacks.id.equals(id)))
        .getSingleOrNull();
    return row != null ? _mapPackFromRow(row) : null;
  }

  Future<void> upsertPack(MapPack pack) async {
    await into(mapPacks).insert(
      db.MapPacksCompanion.insert(
        id: pack.id,
        name: pack.name,
        cells: jsonEncode(pack.cells),
        cellCount: pack.cellCount,
        downloadedAt: pack.downloadedAt,
        lastSyncedAt: Value(pack.lastSyncedAt),
        sizeBytes: Value(pack.sizeBytes),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<void> deletePack(String id) async {
    await (delete(mapPacks)..where(mapPacks.id.equals(id))).go();
  }

  // ============================================================
  // OUTBOX
  // ============================================================

  Future<List<MapOutboxRecord>> getPendingOutbox({int limit = 50}) async {
    final rows = await (select(mapOutbox)
          ..where(mapOutbox.status.equals(OutboxStatus.pending.name))
          ..orderBy([(t) => OrderingTerm.asc(mapOutbox.createdAt)])
          ..limit(limit))
        .get();
    return rows
        .map((row) => _mapOutboxFromRow(row))
        .toList();
  }

  Future<void> insertOutbox(MapOutboxRecord record) async {
    await into(mapOutbox).insert(db.MapOutboxCompanion.insert(
      type: record.type.name,
      payload: jsonEncode(record.payload),
      clientId: record.clientId,
      status: Value(record.status.name),
      createdAt: record.createdAt,
    ));
  }

  Future<void> updateOutboxStatus(int id, OutboxStatus status,
      {String? rejectCode}) async {
    await (update(mapOutbox)..where(mapOutbox.id.equals(id)))
        .write(db.MapOutboxCompanion(
      status: Value(status.name),
      rejectCode: Value(rejectCode),
      syncedAt: status == OutboxStatus.accepted
          ? Value(DateTime.now())
          : const Value.absent(),
    ));
  }

  // ============================================================
  // HELPERS
  // ============================================================

  MapCategory _mapCategoryFromRow(db.MapCategory row) => MapCategory(
        id: row.id,
        name: row.name,
        icon: row.icon,
        color: row.color,
        attributeSchema: jsonDecode(row.attributeSchema) as Map<String, dynamic>,
        isActive: row.isActive,
        sortOrder: row.sortOrder,
      );

  MapSpecialization _mapSpecializationFromRow(db.MapSpecialization row) =>
      MapSpecialization(
        id: row.id,
        categoryId: row.categoryId,
        name: row.name,
        description: row.description,
        isActive: row.isActive,
      );

  MapPlace _mapPlaceFromRow(db.MapPlace row) => MapPlace(
        id: row.id,
        category: MapCategory(
          id: row.categoryId,
          name: '',
          icon: '',
          color: '',
          attributeSchema: {},
          isActive: true,
          sortOrder: 0,
        ),
        specializations: [],
        name: row.name,
        description: row.description,
        location: LatLng(row.latitude, row.longitude),
        addressText: row.addressText,
        phone: row.phone,
        whatsapp: row.whatsapp,
        email: row.email,
        hours: jsonDecode(row.hours) as Map<String, dynamic>,
        attributes: jsonDecode(row.attributes) as Map<String, dynamic>,
        source: PlaceSource.values.byName(row.source),
        externalId: row.externalId,
        status: PlaceStatus.values.byName(row.status),
        verified: row.verified,
        ratingAvg: row.ratingAvg,
        ratingCount: row.ratingCount,
        createdBy: row.createdBy,
        serverUpdatedAt: row.serverUpdatedAt,
        deletedAt: row.deletedAt,
        geohash: row.geohash,
        distance: null,
      );

  MapReview _mapReviewFromRow(db.MapReview row) => MapReview(
        id: row.id,
        placeId: row.placeId,
        userId: row.userId,
        rating: row.rating,
        reviewText: row.reviewText,
        visitedVerified: row.visitedVerified,
        status: ReviewStatus.values.byName(row.status),
        clientId: row.clientId,
        createdAt: row.createdAt,
        editedAt: row.editedAt,
        serverUpdatedAt: row.serverUpdatedAt,
      );

  MapReviewVote _mapReviewVoteFromRow(db.MapReviewVote row) => MapReviewVote(
        reviewId: row.reviewId,
        userId: row.userId,
        helpful: row.helpful,
      );

  fuel_price.MapFuelPriceReport _mapFuelPriceReportFromRow(db.MapFuelPriceReport row) =>
      fuel_price.MapFuelPriceReport(
        id: row.id,
        placeId: row.placeId,
        fuelType: row.fuelType,
        price: row.price,
        currency: row.currency,
        reportedBy: row.reportedBy,
        reportedAt: row.reportedAt,
        clientId: row.clientId,
        serverUpdatedAt: row.serverUpdatedAt,
      );

  MapPlaceEditProposal _mapPlaceEditProposalFromRow(
          db.MapPlaceEditProposal row) =>
      MapPlaceEditProposal(
        id: row.id,
        placeId: row.placeId,
        proposedBy: row.proposedBy,
        changes: jsonDecode(row.changes) as Map<String, dynamic>,
        status: row.status,
        reviewedBy: row.reviewedBy,
        reviewedAt: row.reviewedAt,
        reason: row.reason,
        clientId: row.clientId,
        serverUpdatedAt: row.serverUpdatedAt,
      );

  MapReport _mapReportFromRow(db.MapReport row) => MapReport(
        id: row.id,
        type: ReportType.values.byName(row.type),
        location: LatLng(row.latitude, row.longitude),
        radiusM: row.radiusM,
        note: row.note,
        severity: row.severity,
        createdBy: row.createdBy,
        source: ReportSource.values.byName(row.source),
        createdAt: row.createdAt,
        expiresAt: row.expiresAt,
        confirmations: row.confirmations,
        dismissals: row.dismissals,
        status: ReportStatus.values.byName(row.status),
        serverUpdatedAt: row.serverUpdatedAt,
        geohash: row.geohash,
      );

  MapReportVote _mapReportVoteFromRow(db.MapReportVote row) => MapReportVote(
        reportId: row.reportId,
        userId: row.userId,
        value: ReportVoteValue.values.byName(row.value),
      );

  MapFlag _mapFlagFromRow(db.MapFlag row) => MapFlag(
        id: row.id,
        targetType: FlagTargetType.values.byName(row.targetType),
        targetId: row.targetId,
        reason: FlagReason.values.byName(row.reason),
        note: row.note,
        flaggedBy: row.flaggedBy,
        createdAt: row.createdAt,
        status: FlagStatus.values.byName(row.status),
        handledBy: row.handledBy,
        handledAt: row.handledAt,
        resolutionNote: row.resolutionNote,
      );

  MapUserTrust _mapUserTrustFromRow(db.MapUserTrustData row) => MapUserTrust(
        userId: row.userId,
        level: UserTrustLevel.values[row.level],
        approvedCount: row.approvedCount,
        rejectedCount: row.rejectedCount,
        upheldFlagsCount: row.upheldFlagsCount,
        suspendedUntil: row.suspendedUntil,
      );

  MapReportTypeConfig _mapReportTypeConfigFromRow(db.MapReportTypeConfig row) =>
      MapReportTypeConfig(
        typeKey: row.typeKey,
        name: row.name,
        defaultTtlHours: row.defaultTtlHours,
      );

  MapPack _mapPackFromRow(db.MapPack row) => MapPack(
        id: row.id,
        name: row.name,
        cells: jsonDecode(row.cells) as List<String>,
        cellCount: row.cellCount,
        downloadedAt: row.downloadedAt,
        lastSyncedAt: row.lastSyncedAt,
        sizeBytes: row.sizeBytes,
      );

  MapOutboxRecord _mapOutboxFromRow(db.MapOutboxData row) => MapOutboxRecord(
        id: row.id,
        type: OutboxType.values.byName(row.type),
        payload: jsonDecode(row.payload) as Map<String, dynamic>,
        clientId: row.clientId,
        status: OutboxStatus.values.byName(row.status),
        rejectCode: row.rejectCode,
        createdAt: row.createdAt,
        syncedAt: row.syncedAt,
      );

  // Haversine distance in km
  double _haversineDistance(
      double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0; // Earth radius in km
    final dLat = _deg2rad(lat2 - lat1);
    final dLng = _deg2rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) *
            math.cos(_deg2rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.asin(math.sqrt(a));
    return r * c;
  }

  double _deg2rad(double deg) => deg * math.pi / 180.0;
}
