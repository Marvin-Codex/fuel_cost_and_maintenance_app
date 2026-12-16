import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:latlong2/latlong.dart';

import '../../../database/app_database.dart';
import '../domain/place.dart' as place_domain;
import '../domain/report.dart' as report_domain;
import '../domain/review.dart' as review_domain;
import '../domain/fuel_price.dart' as fuel_price;
import '../domain/specialization.dart' as sp_domain;
import '../domain/place_edit_proposal.dart' as place_edit_proposal;

part 'map_dao.g.dart';

@DriftAccessor(
  tables: [
    MapCategories,
    MapSpecializations,
    MapPlaces,
    MapPlaceSpecializations,
    MapReviews,
    MapReviewVotes,
    MapFuelPriceReports,
    MapPlaceEditProposals,
    MapReports,
    MapReportVotes,
    MapFlags,
    MapModerationActions,
    MapUserTrust,
    MapReportTypeConfigs,
    MapPacks,
    MapOutbox,
  ],
)
class MapDao extends DatabaseAccessor<AppDatabase> with _$MapDaoMixin {
  MapDao(super.database);

  int get schemaVersion => 4;

  // ============================================================
  // CATEGORIES
  // ============================================================

  Future<List<place_domain.MapCategory>> getAllCategories() async {
    final rows = await select(mapCategories).get();
    return rows.map(_mapCategoryRowToDomain).toList();
  }

  Future<void> upsertCategories(List<place_domain.MapCategory> categories) async {
    await batch((batch) {
      for (final cat in categories) {
        batch.insert(
          mapCategories,
          MapCategoriesCompanion.insert(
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

  Future<List<place_domain.MapSpecialization>> getSpecializationsByCategory(String categoryId) async {
    final query = select(mapSpecializations)..where((t) => t.categoryId.equals(categoryId));
    final rows = await query.get();
    return rows.map(_mapSpecializationRowToDomain).toList();
  }

  Future<void> upsertSpecializations(List<place_domain.MapSpecialization> specs) async {
    await batch((batch) {
      for (final spec in specs) {
        batch.insert(
          mapSpecializations,
          MapSpecializationsCompanion.insert(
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

  Future<List<place_domain.MapSpecialization>> getAllActiveSpecializations() async {
    final query = select(mapSpecializations)..where((t) => t.isActive.equals(true));
    final rows = await query.get();
    return rows.map(_mapSpecializationRowToDomain).toList();
  }

  // ============================================================
  // PLACES
  // ============================================================

  Future<List<place_domain.MapPlace>> getPlacesNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? categoryIds,
    List<String>? specializationIds,
  }) async {
    var query = select(mapPlaces)..where((t) => t.deletedAt.isNull());

    if (categoryIds != null && categoryIds.isNotEmpty) {
      query = query..where((t) => t.categoryId.isIn(categoryIds));
    }

    // Add geohash-based filtering for performance
    final geohash = _encodeGeohash(lat, lng, 5);
    final prefix = geohash.substring(0, 4);
    query = query..where((t) => t.geohash.like('$prefix%'));

    final rows = await query.get();

    // Filter by distance in memory (could be optimized with SQL)
    final places = <place_domain.MapPlace>[];
    for (final row in rows) {
      final distance = _haversineDistance(lat, lng, row.latitude, row.longitude);
      if (distance <= radiusKm) {
        final place = await _mapPlaceRowToDomain(row, distance: distance);
        if (specializationIds == null ||
            place.specializations.any((s) => specializationIds.contains(s.id))) {
          places.add(place);
        }
      }
    }

    places.sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
    return places;
  }

  Future<void> upsertPlace(place_domain.MapPlace place) async {
    await transaction(() async {
      // Upsert the place
      await into(mapPlaces).insert(
        MapPlacesCompanion.insert(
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
          geohash: Value(place.geohash ?? _encodeGeohash(place.location.latitude, place.location.longitude, 5)),
        ),
        mode: InsertMode.insertOrReplace,
      );

      // Handle specializations - delete existing and insert new
      await (delete(mapPlaceSpecializations)
            ..where((t) => t.placeId.equals(place.id)))
          .go();

      if (place.specializations.isNotEmpty) {
        await batch((batch) {
          for (final spec in place.specializations) {
            batch.insert(
              mapPlaceSpecializations,
              MapPlaceSpecializationsCompanion.insert(
                placeId: place.id,
                specializationId: spec.id,
                specializationCategoryId: spec.categoryId,
              ),
              mode: InsertMode.insertOrReplace,
            );
          }
        });
      }
    });
  }

  Future<place_domain.MapPlace?> getPlaceById(String id) async {
    final query = select(mapPlaces)
      ..where((t) => t.id.equals(id) & t.deletedAt.isNull());
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _mapPlaceRowToDomain(row);
  }

  Future<List<place_domain.MapPlace>> getUserPendingPlaces(String userId) async {
    final query = select(mapPlaces)
      ..where((t) => t.createdBy.equals(userId) & t.status.equals('pending') & t.deletedAt.isNull());
    final rows = await query.get();
    final places = <place_domain.MapPlace>[];
    for (final row in rows) {
      places.add(await _mapPlaceRowToDomain(row));
    }
    return places;
  }

  // ============================================================
  // PLACE EDIT PROPOSALS
  // ============================================================

  Future<void> upsertProposal(place_edit_proposal.MapPlaceEditProposal proposal) async {
    await into(mapPlaceEditProposals).insert(
      MapPlaceEditProposalsCompanion.insert(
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
  // REVIEWS
  // ============================================================

  Future<List<review_domain.MapReview>> getReviewsForPlace(
    String placeId, {
    review_domain.ReviewStatus? status,
    int limit = 20,
    int offset = 0,
  }) async {
    var query = select(mapReviews)
      ..where((t) => t.placeId.equals(placeId))
      ..limit(limit, offset: offset);

    if (status != null) {
      query = query..where((t) => t.status.equals(status.name));
    }

    query = query..orderBy([
      (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
    ]);

    final rows = await query.get();
    return rows.map(_mapReviewRowToDomain).toList();
  }

  Future<void> upsertReview(review_domain.MapReview review) async {
    await into(mapReviews).insert(
      MapReviewsCompanion.insert(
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

  Future<review_domain.MapReview?> getUserReviewForPlace(String userId, String placeId) async {
    final query = select(mapReviews)
      ..where((t) => t.userId.equals(userId) & t.placeId.equals(placeId));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _mapReviewRowToDomain(row);
  }

  // ============================================================
  // REVIEW VOTES
  // ============================================================

  Future<void> upsertReviewVote(review_domain.MapReviewVote vote) async {
    await into(mapReviewVotes).insert(
      MapReviewVotesCompanion.insert(
        reviewId: vote.reviewId,
        userId: vote.userId,
        helpful: vote.helpful,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<int> getHelpfulCount(String reviewId) async {
    final query = select(mapReviewVotes)
      ..where((t) => t.reviewId.equals(reviewId) & t.helpful.equals(true));
    return (await query.get()).length;
  }

  Future<review_domain.MapReviewVote?> getReviewVote(String reviewId, String userId) async {
    final query = select(mapReviewVotes)
      ..where((t) => t.reviewId.equals(reviewId) & t.userId.equals(userId));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return review_domain.MapReviewVote(
      reviewId: row.reviewId,
      userId: row.userId,
      helpful: row.helpful,
    );
  }

  // ============================================================
  // FUEL PRICE REPORTS
  // ============================================================

  Future<List<fuel_price.MapFuelPriceReport>> getPriceReportsForPlace(String placeId) async {
    final query = select(mapFuelPriceReports)
      ..where((t) => t.placeId.equals(placeId))
      ..orderBy([
        (t) => OrderingTerm(expression: t.reportedAt, mode: OrderingMode.desc),
      ]);
    final rows = await query.get();
    return rows.map(_mapFuelPriceReportRowToDomain).toList();
  }

  Future<void> upsertPriceReport(fuel_price.MapFuelPriceReport report) async {
    await into(mapFuelPriceReports).insert(
      MapFuelPriceReportsCompanion.insert(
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
  // REPORTS
  // ============================================================

  Future<List<report_domain.MapReport>> getActiveReportsNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? typeKeys,
  }) async {
    var query = select(mapReports)
      ..where((t) => t.status.equals('active') & t.expiresAt.isBiggerThanValue(DateTime.now()));

    if (typeKeys != null && typeKeys.isNotEmpty) {
      query = query..where((t) => t.type.isIn(typeKeys));
    }

    // Add geohash filtering
    final geohash = _encodeGeohash(lat, lng, 5);
    final prefix = geohash.substring(0, 4);
    query = query..where((t) => t.geohash.like('$prefix%'));

    final rows = await query.get();
    final reports = <report_domain.MapReport>[];
    for (final row in rows) {
      final distance = _haversineDistance(lat, lng, row.latitude, row.longitude);
      if (distance <= radiusKm) {
        reports.add(_mapReportRowToDomain(row, distance: distance));
      }
    }
    reports.sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
    return reports;
  }

  Future<void> upsertReport(report_domain.MapReport report) async {
    await into(mapReports).insert(
      MapReportsCompanion.insert(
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
        geohash: Value(report.geohash ?? _encodeGeohash(report.location.latitude, report.location.longitude, 5)),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<report_domain.MapReport?> getReportById(String id) async {
    final query = select(mapReports)
      ..where((t) => t.id.equals(id));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _mapReportRowToDomain(row);
  }

  // ============================================================
  // REPORT VOTES
  // ============================================================

  Future<void> upsertReportVote(report_domain.MapReportVote vote) async {
    await into(mapReportVotes).insert(
      MapReportVotesCompanion.insert(
        reportId: vote.reportId,
        userId: vote.userId,
        value: vote.value.name,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  // ============================================================
  // REPORT TYPE CONFIGS
  // ============================================================

  Future<List<report_domain.MapReportTypeConfig>> getAllReportTypeConfigs() async {
    final rows = await select(mapReportTypeConfigs).get();
    return rows.map((r) => report_domain.MapReportTypeConfig(
      typeKey: r.typeKey,
      name: r.name,
      defaultTtlHours: r.defaultTtlHours,
    )).toList();
  }

  Future<void> upsertReportTypeConfigs(List<report_domain.MapReportTypeConfig> configs) async {
    await batch((batch) {
      for (final config in configs) {
        batch.insert(
          mapReportTypeConfigs,
          MapReportTypeConfigsCompanion.insert(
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
  // FLAGS
  // ============================================================

  Future<void> upsertFlag(sp_domain.MapFlag flag) async {
    await into(mapFlags).insert(
      MapFlagsCompanion.insert(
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

  // ============================================================
  // MAP PACKS
  // ============================================================

  Future<List<sp_domain.MapPack>> getAllPacks() async {
    final rows = await select(mapPacks).get();
    return rows.map((r) => sp_domain.MapPack(
      id: r.id,
      name: r.name,
      cells: jsonDecode(r.cells) as List<String>,
      cellCount: r.cellCount,
      downloadedAt: r.downloadedAt,
      lastSyncedAt: r.lastSyncedAt,
      sizeBytes: r.sizeBytes,
    )).toList();
  }

  Future<void> upsertPack(sp_domain.MapPack pack) async {
    await into(mapPacks).insert(
      MapPacksCompanion.insert(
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

  Future<sp_domain.MapPack?> getPackById(String id) async {
    final query = select(mapPacks)..where((t) => t.id.equals(id));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return sp_domain.MapPack(
      id: row.id,
      name: row.name,
      cells: jsonDecode(row.cells) as List<String>,
      cellCount: row.cellCount,
      downloadedAt: row.downloadedAt,
      lastSyncedAt: row.lastSyncedAt,
      sizeBytes: row.sizeBytes,
    );
  }

  Future<void> deletePack(String id) async {
    await (delete(mapPacks)..where((t) => t.id.equals(id))).go();
  }

  // ============================================================
  // USER TRUST
  // ============================================================

  Future<sp_domain.MapUserTrust?> getUserTrust(String userId) async {
    final query = select(mapUserTrust)..where((t) => t.userId.equals(userId));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return sp_domain.MapUserTrust(
      userId: row.userId,
      level: sp_domain.UserTrustLevel.values[row.level],
      approvedCount: row.approvedCount,
      rejectedCount: row.rejectedCount,
      upheldFlagsCount: row.upheldFlagsCount,
      suspendedUntil: row.suspendedUntil,
    );
  }

  // ============================================================
  // OUTBOX
  // ============================================================

  Future<void> insertOutbox(sp_domain.MapOutboxRecord record) async {
    await into(mapOutbox).insert(
      MapOutboxCompanion.insert(
        type: record.type.name,
        payload: jsonEncode(record.payload),
        clientId: record.clientId,
        status: Value(record.status.name),
        rejectCode: Value(record.rejectCode),
        createdAt: record.createdAt,
        syncedAt: Value(record.syncedAt),
      ),
    );
  }

  Future<List<sp_domain.MapOutboxRecord>> getPendingOutbox({int limit = 50}) async {
    final query = select(mapOutbox)
      ..where((t) => t.status.equals('pending'))
      ..orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
      ])
      ..limit(limit);
    final rows = await query.get();
    return rows.map((r) => sp_domain.MapOutboxRecord(
      id: r.id,
      type: sp_domain.OutboxType.values.byName(r.type),
      payload: jsonDecode(r.payload) as Map<String, dynamic>,
      clientId: r.clientId,
      status: sp_domain.OutboxStatus.values.byName(r.status),
      rejectCode: r.rejectCode,
      createdAt: r.createdAt,
      syncedAt: r.syncedAt,
    )).toList();
  }

  Future<void> updateOutboxStatus(int id, sp_domain.OutboxStatus status, {String? rejectCode}) async {
    await (update(mapOutbox)..where((t) => t.id.equals(id))).write(
      MapOutboxCompanion(
        status: Value(status.name),
        rejectCode: Value(rejectCode),
        syncedAt: Value(status == sp_domain.OutboxStatus.accepted ? DateTime.now() : null),
      ),
    );
  }

  // ============================================================
  // HELPER METHODS
  // ============================================================

  place_domain.MapCategory _mapCategoryRowToDomain(MapCategoryRow row) {
    return place_domain.MapCategory(
      id: row.id,
      name: row.name,
      icon: row.icon,
      color: row.color,
      attributeSchema: jsonDecode(row.attributeSchema) as Map<String, dynamic>,
      isActive: row.isActive,
      sortOrder: row.sortOrder,
    );
  }

  place_domain.MapSpecialization _mapSpecializationRowToDomain(MapSpecializationRow row) {
    return place_domain.MapSpecialization(
      id: row.id,
      categoryId: row.categoryId,
      name: row.name,
      description: row.description,
      isActive: row.isActive,
    );
  }

  Future<place_domain.MapPlace> _mapPlaceRowToDomain(MapPlaceRow row, {double? distance}) async {
    // Get category
    final catQuery = select(mapCategories)..where((t) => t.id.equals(row.categoryId));
    final catRow = await catQuery.getSingleOrNull();
    if (catRow == null) {
      throw StateError('Category not found: ${row.categoryId}');
    }
    final category = _mapCategoryRowToDomain(catRow);

    // Get specializations
    final specQuery = select(mapPlaceSpecializations)
      ..where((t) => t.placeId.equals(row.id));
    final specRows = await specQuery.get();
    final specializations = <place_domain.MapSpecialization>[];
    for (final specRow in specRows) {
      final specDetailQuery = select(mapSpecializations)
        ..where((t) => t.id.equals(specRow.specializationId) & t.categoryId.equals(specRow.specializationCategoryId));
      final specDetail = await specDetailQuery.getSingleOrNull();
      if (specDetail != null) {
        specializations.add(_mapSpecializationRowToDomain(specDetail));
      }
    }

    return place_domain.MapPlace(
      id: row.id,
      category: category,
      specializations: specializations,
      name: row.name,
      description: row.description,
      location: LatLng(row.latitude, row.longitude),
      addressText: row.addressText,
      phone: row.phone,
      whatsapp: row.whatsapp,
      email: row.email,
      hours: jsonDecode(row.hours) as Map<String, dynamic>,
      attributes: jsonDecode(row.attributes) as Map<String, dynamic>,
      source: place_domain.PlaceSource.values.byName(row.source),
      externalId: row.externalId,
      status: place_domain.PlaceStatus.values.byName(row.status),
      verified: row.verified,
      ratingAvg: row.ratingAvg,
      ratingCount: row.ratingCount,
      createdBy: row.createdBy,
      serverUpdatedAt: row.serverUpdatedAt,
      deletedAt: row.deletedAt,
      geohash: row.geohash,
      distance: distance,
    );
  }

  review_domain.MapReview _mapReviewRowToDomain(MapReviewRow row) {
    return review_domain.MapReview(
      id: row.id,
      placeId: row.placeId,
      userId: row.userId,
      rating: row.rating,
      reviewText: row.reviewText,
      visitedVerified: row.visitedVerified,
      status: review_domain.ReviewStatus.values.byName(row.status),
      clientId: row.clientId,
      createdAt: row.createdAt,
      editedAt: row.editedAt,
      serverUpdatedAt: row.serverUpdatedAt,
    );
  }

  fuel_price.MapFuelPriceReport _mapFuelPriceReportRowToDomain(MapFuelPriceReportRow row) {
    return fuel_price.MapFuelPriceReport(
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
  }

  report_domain.MapReport _mapReportRowToDomain(MapReportRow row, {double? distance}) {
    return report_domain.MapReport(
      id: row.id,
      type: report_domain.ReportType.values.byName(row.type),
      location: LatLng(row.latitude, row.longitude),
      radiusM: row.radiusM,
      note: row.note,
      severity: row.severity,
      createdBy: row.createdBy,
      source: report_domain.ReportSource.values.byName(row.source),
      createdAt: row.createdAt,
      expiresAt: row.expiresAt,
      confirmations: row.confirmations,
      dismissals: row.dismissals,
      status: report_domain.ReportStatus.values.byName(row.status),
      serverUpdatedAt: row.serverUpdatedAt,
      geohash: row.geohash,
      distance: distance,
    );
  }

  String _encodeGeohash(double lat, double lng, int precision) {
    // Simplified geohash encoding for precision 5
    // In production, use a proper geohash library
    const base32 = '0123456789bcdefghjkmnpqrstuvwxyz';
    double minLat = -90, maxLat = 90;
    double minLng = -180, maxLng = 180;
    String hash = '';
    int bit = 0;
    int ch = 0;
    bool even = true;

    while (hash.length < precision) {
      if (even) {
        double mid = (minLng + maxLng) / 2;
        if (lng > mid) {
          ch = (ch << 1) | 1;
          minLng = mid;
        } else {
          ch = (ch << 1) | 0;
          maxLng = mid;
        }
      } else {
        double mid = (minLat + maxLat) / 2;
        if (lat > mid) {
          ch = (ch << 1) | 1;
          minLat = mid;
        } else {
          ch = (ch << 1) | 0;
          maxLat = mid;
        }
      }
      even = !even;
      bit++;
      if (bit == 5) {
        hash += base32[ch];
        bit = 0;
        ch = 0;
      }
    }
    return hash;
  }

  double _haversineDistance(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0; // Earth radius in km
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) * math.cos(_toRadians(lat2)) *
        math.sin(dLng / 2) * math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return R * c;
  }

  double _toRadians(double deg) => deg * math.pi / 180.0;
}