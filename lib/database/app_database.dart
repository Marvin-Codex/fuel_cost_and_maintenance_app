import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'app_database.g.dart';

class Vehicles extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get type => text().withLength(min: 1, max: 50)();
  TextColumn get manufacturer => text().withLength(min: 1, max: 100)();
  TextColumn get model => text().withLength(min: 1, max: 100)();
  IntColumn get year => integer()();
  TextColumn get engine => text().withLength(min: 1, max: 100)();
  TextColumn get fuelType => text().withLength(min: 1, max: 50)();
  RealColumn get tankCapacityLitres => real()();
  RealColumn get referenceConsumption => real()();
  IntColumn get seatingCapacity => integer().nullable()();
  RealColumn get payloadCapacityKg => real().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class FuelRecords extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)();
  TextColumn get vehicleId =>
      text().withLength(min: 1, max: 100).references(Vehicles, #id)();
  RealColumn get litres => real()();
  RealColumn get cost => real()();
  RealColumn get odometer => real()();
  DateTimeColumn get filledAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Trips extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)();
  TextColumn get vehicleId =>
      text().withLength(min: 1, max: 100).references(Vehicles, #id)();
  TextColumn get startLocation => text().withLength(min: 1, max: 200)();
  TextColumn get destination => text().withLength(min: 1, max: 200)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  RealColumn get distanceKm => real()();
  IntColumn get startOdometerKm => integer().nullable()();
  IntColumn get endOdometerKm => integer().nullable()();
  RealColumn get fuelConsumedLiters => real().nullable()();
  RealColumn get fuelPricePerLiter => real().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get clientId => text().withLength(min: 0, max: 100).nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Data class is named `GpsPointRecord` so the generated row type does not
/// clash with the domain `GpsPoint` model in `lib/models/gps_point.dart`.
@DataClassName('GpsPointRecord')
class GpsPoints extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)();
  TextColumn get tripId =>
      text().withLength(min: 1, max: 100).references(Trips, #id)();
  TextColumn get vehicleId =>
      text().withLength(min: 1, max: 100).references(Vehicles, #id)();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get altitude => real().nullable()();
  RealColumn get speedKmh => real().nullable()();
  RealColumn get heading => real().nullable()();
  IntColumn get odometer => integer().nullable()();
  RealColumn get speedAccuracyKmh => real().nullable()();
  RealColumn get horizontalAccuracy => real().nullable()();
  DateTimeColumn get timestamp => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  /// Set once the point has been batch-uploaded to the server, so restarts
  /// never re-upload the same points.
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class MaintenanceRecords extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)();
  TextColumn get vehicleId =>
      text().withLength(min: 1, max: 100).references(Vehicles, #id)();
  TextColumn get serviceType => text().withLength(min: 1, max: 100)();
  DateTimeColumn get serviceDate => dateTime()();
  IntColumn get odometerKm => integer()();
  RealColumn get cost => real()();
  TextColumn get partsReplaced =>
      text().withLength(min: 0, max: 2000)(); // JSON-encoded list
  TextColumn get technician => text().withLength(min: 0, max: 200)();
  TextColumn get serviceCenter => text().withLength(min: 0, max: 200)();
  TextColumn get notes => text().withLength(min: 0, max: 2000)();

  @override
  Set<Column> get primaryKey => {id};
}

class SyncQueue extends Table {
  // autoIncrement() already makes this the primary key.
  IntColumn get id => integer().autoIncrement()();
  // Dart name avoids clashing with Table.tableName; SQL column stays "table_name".
  TextColumn get targetTable =>
      text().named('table_name').withLength(min: 1, max: 50)();
  TextColumn get recordId => text().withLength(min: 1, max: 100)();
  TextColumn get operation =>
      text().withLength(min: 1, max: 20)(); // create, update, delete
  TextColumn get payload => text().withLength(min: 0)(); // JSON-encoded
  DateTimeColumn get createdAt => dateTime()();
}

/// ===== Community Map Tables (Phase 1) =====

/// Taxonomy categories (mechanic, fuel, ev_charging, battery_swap, lodging...)
@DataClassName('MapCategoryRow')
class MapCategories extends Table {
  TextColumn get id => text().withLength(min: 1, max: 50)(); // key: 'fuel', 'mechanic', etc.
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get icon => text().withLength(min: 1, max: 40)();
  TextColumn get color => text().withLength(min: 1, max: 9)(); // hex with alpha e.g. #FF0000FF
  TextColumn get attributeSchema => text().withDefault(const Constant('{}'))(); // JSON schema
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Specializations scoped to a category (e.g., 'engine' under 'mechanic')
@DataClassName('MapSpecializationRow')
class MapSpecializations extends Table {
  TextColumn get id => text().withLength(min: 1, max: 50)(); // key
  TextColumn get categoryId =>
      text().withLength(min: 1, max: 50).references(MapCategories, #id)();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id, categoryId};
}

/// Places (mechanics, fuel stations, EV chargers, lodging, etc.)
@DataClassName('MapPlaceRow')
class MapPlaces extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get categoryId =>
      text().withLength(min: 1, max: 50).references(MapCategories, #id)();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get description => text().withDefault(const Constant(''))();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  TextColumn get addressText => text().withLength(min: 0, max: 240).nullable()();
  TextColumn get phone => text().withLength(min: 0, max: 32).nullable()();
  TextColumn get whatsapp => text().withLength(min: 0, max: 32).nullable()();
  TextColumn get email => text().withLength(min: 0, max: 100).nullable()();
  TextColumn get hours => text().withDefault(const Constant('{}'))(); // JSON
  TextColumn get attributes => text().withDefault(const Constant('{}'))(); // JSON
  TextColumn get source => text().withLength(min: 1, max: 20)(); // osm, ocm, staff, user
  TextColumn get externalId => text().withLength(min: 0, max: 40).nullable()();
  TextColumn get status => text().withLength(min: 1, max: 20)(); // pending, approved, hidden
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  RealColumn get ratingAvg => real().withDefault(const Constant(0.0))();
  IntColumn get ratingCount => integer().withDefault(const Constant(0))();
  TextColumn get createdBy => text().withLength(min: 0, max: 100).nullable()();
  DateTimeColumn get serverUpdatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get geohash => text().withLength(min: 0, max: 12).nullable()(); // precision 5
  RealColumn get distance => real().nullable()(); // computed by nearby query

  @override
  Set<Column> get primaryKey => {id};
}

/// Place <-> Specialization many-to-many
@DataClassName('MapPlaceSpecializationRow')
class MapPlaceSpecializations extends Table {
  TextColumn get placeId =>
      text().withLength(min: 1, max: 100).references(MapPlaces, #id)();
  TextColumn get specializationId =>
      text().withLength(min: 1, max: 50).references(MapSpecializations, #id)();
  TextColumn get specializationCategoryId =>
      text().withLength(min: 1, max: 50).references(MapSpecializations, #categoryId)();

  @override
  Set<Column> get primaryKey => {placeId, specializationId, specializationCategoryId};
}

/// Reviews (one per user per place)
@DataClassName('MapReviewRow')
class MapReviews extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get placeId =>
      text().withLength(min: 1, max: 100).references(MapPlaces, #id)();
  TextColumn get userId => text().withLength(min: 1, max: 100)();
  IntColumn get rating => integer()(); // 1..5
  TextColumn get reviewText => text().withLength(min: 0, max: 1500).withDefault(const Constant(''))();
  BoolColumn get visitedVerified => boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withLength(min: 1, max: 20)(); // published, pending, hidden
  TextColumn get clientId => text().withLength(min: 1, max: 64)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get editedAt => dateTime().nullable()();
  DateTimeColumn get serverUpdatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Review helpful votes
@DataClassName('MapReviewVoteRow')
class MapReviewVotes extends Table {
  TextColumn get reviewId =>
      text().withLength(min: 1, max: 100).references(MapReviews, #id)();
  TextColumn get userId => text().withLength(min: 1, max: 100)();
  BoolColumn get helpful => boolean()();

  @override
  Set<Column> get primaryKey => {reviewId, userId};
}

/// Fuel price reports (append-only)
@DataClassName('MapFuelPriceReportRow')
class MapFuelPriceReports extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get placeId =>
      text().withLength(min: 1, max: 100).references(MapPlaces, #id)();
  TextColumn get fuelType => text().withLength(min: 1, max: 50)();
  RealColumn get price => real()();
  TextColumn get currency => text().withLength(min: 3, max: 3).withDefault(const Constant('USD'))();
  TextColumn get reportedBy => text().withLength(min: 1, max: 100)();
  DateTimeColumn get reportedAt => dateTime()();
  TextColumn get clientId => text().withLength(min: 1, max: 64)();
  DateTimeColumn get serverUpdatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Place edit proposals
@DataClassName('MapPlaceEditProposalRow')
class MapPlaceEditProposals extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get placeId =>
      text().withLength(min: 1, max: 100).references(MapPlaces, #id)();
  TextColumn get proposedBy => text().withLength(min: 1, max: 100)();
  TextColumn get changes => text()(); // JSON
  TextColumn get status => text().withLength(min: 1, max: 20)(); // pending, accepted, rejected
  TextColumn get reviewedBy => text().withLength(min: 0, max: 100).nullable()();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  TextColumn get reason => text().nullable()();
  TextColumn get clientId => text().withLength(min: 1, max: 64)();
  DateTimeColumn get serverUpdatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Reports (hazards, traffic, roadworks)
@DataClassName('MapReportRow')
class MapReports extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get type => text().withLength(min: 1, max: 20)(); // danger, accident, traffic, roadwork, closure, flood, police, hazard
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  IntColumn get radiusM => integer().withDefault(const Constant(200))();
  TextColumn get note => text().withLength(min: 0, max: 240).withDefault(const Constant(''))();
  IntColumn get severity => integer().withDefault(const Constant(1))(); // 1..3
  TextColumn get createdBy => text().withLength(min: 0, max: 100).nullable()();
  TextColumn get source => text().withLength(min: 1, max: 10)(); // user, staff
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  IntColumn get confirmations => integer().withDefault(const Constant(0))();
  IntColumn get dismissals => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withLength(min: 1, max: 20)(); // active, expired, hidden
  DateTimeColumn get serverUpdatedAt => dateTime()();
  TextColumn get geohash => text().withLength(min: 0, max: 12).nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Report votes (confirm/dismiss)
@DataClassName('MapReportVoteRow')
class MapReportVotes extends Table {
  TextColumn get reportId =>
      text().withLength(min: 1, max: 100).references(MapReports, #id)();
  TextColumn get userId => text().withLength(min: 1, max: 100)();
  TextColumn get value => text().withLength(min: 1, max: 10)(); // confirm, dismiss

  @override
  Set<Column> get primaryKey => {reportId, userId};
}

/// Flags (any user can flag any content)
@DataClassName('MapFlagRow')
class MapFlags extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get targetType => text().withLength(min: 1, max: 20)(); // place, review, report, proposal
  TextColumn get targetId => text().withLength(min: 1, max: 100)();
  TextColumn get reason => text().withLength(min: 1, max: 20)(); // spam, wrong, abusive, unsafe, duplicate, other
  TextColumn get note => text().withLength(min: 0, max: 300).withDefault(const Constant(''))();
  TextColumn get flaggedBy => text().withLength(min: 1, max: 100)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get status => text().withLength(min: 1, max: 20)(); // open, upheld, dismissed
  TextColumn get handledBy => text().withLength(min: 0, max: 100).nullable()();
  DateTimeColumn get handledAt => dateTime().nullable()();
  TextColumn get resolutionNote => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Moderation action audit log
@DataClassName('MapModerationActionRow')
class MapModerationActions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get actor => text().withLength(min: 1, max: 100)();
  TextColumn get action => text().withLength(min: 1, max: 20)(); // hide, restore, approve, reject, edit, suspend
  TextColumn get targetType => text().withLength(min: 1, max: 20)();
  TextColumn get targetId => text().withLength(min: 1, max: 100)();
  TextColumn get before => text().withDefault(const Constant('{}'))(); // JSON
  TextColumn get after => text().withDefault(const Constant('{}'))(); // JSON
  TextColumn get reason => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

/// User trust profile
@DataClassName('MapUserTrustRow')
class MapUserTrust extends Table {
  TextColumn get userId => text().withLength(min: 1, max: 100)();
  IntColumn get level => integer().withDefault(const Constant(0))(); // 0 new, 1 basic, 2 trusted
  IntColumn get approvedCount => integer().withDefault(const Constant(0))();
  IntColumn get rejectedCount => integer().withDefault(const Constant(0))();
  IntColumn get upheldFlagsCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get suspendedUntil => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {userId};
}

/// Report type configurations (TTL per type)
@DataClassName('MapReportTypeConfigRow')
class MapReportTypeConfigs extends Table {
  TextColumn get typeKey => text().withLength(min: 1, max: 20)(); // danger, accident, traffic, etc.
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get defaultTtlHours => integer()();

  @override
  Set<Column> get primaryKey => {typeKey};
}

/// Downloaded map packs (geohash cells)
@DataClassName('MapPackRow')
class MapPacks extends Table {
  TextColumn get id => text().withLength(min: 1, max: 100)(); // UUID
  TextColumn get name => text().withLength(min: 1, max: 100)(); // user-friendly name
  TextColumn get cells => text()(); // JSON array of geohash strings
  IntColumn get cellCount => integer()();
  DateTimeColumn get downloadedAt => dateTime()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  RealColumn get sizeBytes => real().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Outbox for queued writes (offline-first)
@DataClassName('MapOutboxRow')
class MapOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text().withLength(min: 1, max: 30)(); // place.suggest, place.proposal, review.create, review.update, price.report, report.create, report.vote, flag.create
  TextColumn get payload => text()(); // JSON
  TextColumn get clientId => text().withLength(min: 1, max: 64)(); // for idempotency
  TextColumn get status => text().withLength(min: 1, max: 20).withDefault(const Constant('pending'))(); // pending, accepted, rejected
  TextColumn get rejectCode => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
}

@DriftDatabase(
    tables: [
      Vehicles, FuelRecords, Trips, GpsPoints, MaintenanceRecords, SyncQueue,
      MapCategories, MapSpecializations, MapPlaces, MapPlaceSpecializations,
      MapReviews, MapReviewVotes, MapFuelPriceReports, MapPlaceEditProposals,
      MapReports, MapReportVotes, MapFlags, MapModerationActions, MapUserTrust,
      MapReportTypeConfigs, MapPacks, MapOutbox,
    ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) await migrator.addColumn(vehicles, vehicles.isActive);
          if (from < 3) await migrator.createTable(gpsPoints);
          if (from < 4) {
            await migrator.createTable(mapCategories);
            await migrator.createTable(mapSpecializations);
            await migrator.createTable(mapPlaces);
            await migrator.createTable(mapPlaceSpecializations);
            await migrator.createTable(mapReviews);
            await migrator.createTable(mapReviewVotes);
            await migrator.createTable(mapFuelPriceReports);
            await migrator.createTable(mapPlaceEditProposals);
            await migrator.createTable(mapReports);
            await migrator.createTable(mapReportVotes);
            await migrator.createTable(mapFlags);
            await migrator.createTable(mapModerationActions);
            await migrator.createTable(mapUserTrust);
            await migrator.createTable(mapReportTypeConfigs);
            await migrator.createTable(mapPacks);
            await migrator.createTable(mapOutbox);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'app.db'));
    return NativeDatabase.createBackgroundConnection(file);
  });
}
