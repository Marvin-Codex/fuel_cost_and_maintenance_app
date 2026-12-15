import 'package:latlong2/latlong.dart';

/// Report type enum
enum ReportType {
  danger,
  accident,
  traffic,
  roadwork,
  closure,
  flood,
  police,
  hazard,
}

/// Report source enum
enum ReportSource { user, staff }

/// Report status enum
enum ReportStatus { active, expired, hidden }

/// Report model
class MapReport {
  final String id;
  final ReportType type;
  final LatLng location;
  final int radiusM;
  final String note;
  final int severity; // 1..3
  final String? createdBy;
  final ReportSource source;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int confirmations;
  final int dismissals;
  final ReportStatus status;
  final DateTime serverUpdatedAt;
  final String? geohash;
  final double? distance;

  const MapReport({
    required this.id,
    required this.type,
    required this.location,
    required this.radiusM,
    required this.note,
    required this.severity,
    this.createdBy,
    required this.source,
    required this.createdAt,
    required this.expiresAt,
    required this.confirmations,
    required this.dismissals,
    required this.status,
    required this.serverUpdatedAt,
    this.geohash,
    this.distance,
  });

  factory MapReport.fromJson(Map<String, dynamic> json) => MapReport(
        id: json['id'] as String,
        type: ReportType.values.byName(json['type'] as String),
        location: LatLng(
          (json['lat'] as num?)?.toDouble() ?? (json['latitude'] as num).toDouble(),
          (json['lng'] as num?)?.toDouble() ?? (json['longitude'] as num).toDouble(),
        ),
        radiusM: json['radius_m'] as int? ?? json['radius'] as int? ?? 200,
        note: json['note'] as String? ?? '',
        severity: json['severity'] as int? ?? 1,
        createdBy: json['created_by'] as String?,
        source: ReportSource.values.byName(json['source'] as String),
        createdAt: DateTime.parse(json['created_at'] as String),
        expiresAt: DateTime.parse(json['expires_at'] as String),
        confirmations: json['confirmations'] as int? ?? 0,
        dismissals: json['dismissals'] as int? ?? 0,
        status: ReportStatus.values.byName(json['status'] as String),
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
        geohash: json['geohash'] as String?,
        distance: (json['distance'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'lat': location.latitude,
        'lng': location.longitude,
        'radius_m': radiusM,
        'note': note,
        'severity': severity,
        'created_by': createdBy,
        'source': source.name,
        'created_at': createdAt.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'confirmations': confirmations,
        'dismissals': dismissals,
        'status': status.name,
        'server_updated_at': serverUpdatedAt.toIso8601String(),
        'geohash': geohash,
        'distance': distance,
      };

  /// Check if the report is expired
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Check if the report should be auto-hidden (dismissals >= confirmations + 3)
  bool get shouldAutoHide => dismissals >= confirmations + 3;

  MapReport copyWith({
    String? id,
    ReportType? type,
    LatLng? location,
    int? radiusM,
    String? note,
    int? severity,
    String? createdBy,
    ReportSource? source,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? confirmations,
    int? dismissals,
    ReportStatus? status,
    DateTime? serverUpdatedAt,
    String? geohash,
    double? distance,
  }) =>
      MapReport(
        id: id ?? this.id,
        type: type ?? this.type,
        location: location ?? this.location,
        radiusM: radiusM ?? this.radiusM,
        note: note ?? this.note,
        severity: severity ?? this.severity,
        createdBy: createdBy ?? this.createdBy,
        source: source ?? this.source,
        createdAt: createdAt ?? this.createdAt,
        expiresAt: expiresAt ?? this.expiresAt,
        confirmations: confirmations ?? this.confirmations,
        dismissals: dismissals ?? this.dismissals,
        status: status ?? this.status,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
        geohash: geohash ?? this.geohash,
        distance: distance ?? this.distance,
      );
}

/// Report vote (confirm or dismiss)
enum ReportVoteValue { confirm, dismiss }

class MapReportVote {
  final String reportId;
  final String userId;
  final ReportVoteValue value;

  const MapReportVote({
    required this.reportId,
    required this.userId,
    required this.value,
  });

  factory MapReportVote.fromJson(Map<String, dynamic> json) => MapReportVote(
        reportId: json['report'] as String? ?? json['report_id'] as String,
        userId: json['user'] as String? ?? json['user_id'] as String,
        value: ReportVoteValue.values.byName(json['value'] as String),
      );

  Map<String, dynamic> toJson() => {
        'report': reportId,
        'user': userId,
        'value': value.name,
      };
}

/// Report type configuration (TTL per type)
class MapReportTypeConfig {
  final String typeKey;
  final String name;
  final int defaultTtlHours;

  const MapReportTypeConfig({
    required this.typeKey,
    required this.name,
    required this.defaultTtlHours,
  });

  factory MapReportTypeConfig.fromJson(Map<String, dynamic> json) => MapReportTypeConfig(
        typeKey: json['type_key'] as String,
        name: json['name'] as String,
        defaultTtlHours: json['default_ttl_hours'] as int,
      );

  Map<String, dynamic> toJson() => {
        'type_key': typeKey,
        'name': name,
        'default_ttl_hours': defaultTtlHours,
      };
}