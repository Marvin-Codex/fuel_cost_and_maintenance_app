/// Flag target type enum
enum FlagTargetType { place, review, report, proposal }

/// Flag reason enum
enum FlagReason { spam, wrong, abusive, unsafe, duplicate, other }

/// Flag status enum
enum FlagStatus { open, upheld, dismissed }

/// Flag model
class MapFlag {
  final String id;
  final FlagTargetType targetType;
  final String targetId;
  final FlagReason reason;
  final String note;
  final String flaggedBy;
  final DateTime createdAt;
  final FlagStatus status;
  final String? handledBy;
  final DateTime? handledAt;
  final String? resolutionNote;

  const MapFlag({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.note,
    required this.flaggedBy,
    required this.createdAt,
    required this.status,
    this.handledBy,
    this.handledAt,
    this.resolutionNote,
  });

  factory MapFlag.fromJson(Map<String, dynamic> json) => MapFlag(
        id: json['id'] as String,
        targetType: FlagTargetType.values.byName(json['target_type'] as String),
        targetId: json['target_id'] as String,
        reason: FlagReason.values.byName(json['reason'] as String),
        note: json['note'] as String? ?? '',
        flaggedBy: json['flagged_by'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        status: FlagStatus.values.byName(json['status'] as String),
        handledBy: json['handled_by'] as String?,
        handledAt: json['handled_at'] != null
            ? DateTime.parse(json['handled_at'] as String)
            : null,
        resolutionNote: json['resolution_note'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'target_type': targetType.name,
        'target_id': targetId,
        'reason': reason.name,
        'note': note,
        'flagged_by': flaggedBy,
        'created_at': createdAt.toIso8601String(),
        'status': status.name,
        'handled_by': handledBy,
        'handled_at': handledAt?.toIso8601String(),
        'resolution_note': resolutionNote,
      };
}

/// Moderation action type enum
enum ModerationActionType { hide, restore, approve, reject, edit, suspend }

/// Moderation action model (audit log)
class MapModerationAction {
  final int id;
  final String actor;
  final ModerationActionType action;
  final String targetType;
  final String targetId;
  final Map<String, dynamic> before;
  final Map<String, dynamic> after;
  final String? reason;
  final DateTime createdAt;

  const MapModerationAction({
    required this.id,
    required this.actor,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.before,
    required this.after,
    this.reason,
    required this.createdAt,
  });

  factory MapModerationAction.fromJson(Map<String, dynamic> json) => MapModerationAction(
        id: json['id'] as int,
        actor: json['actor'] as String,
        action: ModerationActionType.values.byName(json['action'] as String),
        targetType: json['target_type'] as String,
        targetId: json['target_id'] as String,
        before: json['before'] as Map<String, dynamic>? ?? {},
        after: json['after'] as Map<String, dynamic>? ?? {},
        reason: json['reason'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'actor': actor,
        'action': action.name,
        'target_type': targetType,
        'target_id': targetId,
        'before': before,
        'after': after,
        'reason': reason,
        'created_at': createdAt.toIso8601String(),
      };
}

/// User trust level enum
enum UserTrustLevel { newUser, basic, trusted }

/// User trust profile
class MapUserTrust {
  final String userId;
  final UserTrustLevel level;
  final int approvedCount;
  final int rejectedCount;
  final int upheldFlagsCount;
  final DateTime? suspendedUntil;

  const MapUserTrust({
    required this.userId,
    required this.level,
    required this.approvedCount,
    required this.rejectedCount,
    required this.upheldFlagsCount,
    this.suspendedUntil,
  });

  factory MapUserTrust.fromJson(Map<String, dynamic> json) => MapUserTrust(
        userId: json['user_id'] as String? ?? json['user'] as String,
        level: UserTrustLevel.values[json['level'] as int? ?? 0],
        approvedCount: json['approved_count'] as int? ?? 0,
        rejectedCount: json['rejected_count'] as int? ?? 0,
        upheldFlagsCount: json['upheld_flags_count'] as int? ?? 0,
        suspendedUntil: json['suspended_until'] != null
            ? DateTime.parse(json['suspended_until'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'level': level.index,
        'approved_count': approvedCount,
        'rejected_count': rejectedCount,
        'upheld_flags_count': upheldFlagsCount,
        'suspended_until': suspendedUntil?.toIso8601String(),
      };

  /// Check if user is suspended
  bool get isSuspended =>
      suspendedUntil != null && DateTime.now().isBefore(suspendedUntil!);

  MapUserTrust copyWith({
    String? userId,
    UserTrustLevel? level,
    int? approvedCount,
    int? rejectedCount,
    int? upheldFlagsCount,
    DateTime? suspendedUntil,
  }) =>
      MapUserTrust(
        userId: userId ?? this.userId,
        level: level ?? this.level,
        approvedCount: approvedCount ?? this.approvedCount,
        rejectedCount: rejectedCount ?? this.rejectedCount,
        upheldFlagsCount: upheldFlagsCount ?? this.upheldFlagsCount,
        suspendedUntil: suspendedUntil ?? this.suspendedUntil,
      );
}

/// Downloaded map pack
class MapPack {
  final String id;
  final String name;
  final List<String> cells; // geohash precision 5
  final int cellCount;
  final DateTime downloadedAt;
  final DateTime? lastSyncedAt;
  final double? sizeBytes;

  const MapPack({
    required this.id,
    required this.name,
    required this.cells,
    required this.cellCount,
    required this.downloadedAt,
    this.lastSyncedAt,
    this.sizeBytes,
  });

  factory MapPack.fromJson(Map<String, dynamic> json) => MapPack(
        id: json['id'] as String,
        name: json['name'] as String,
        cells: (json['cells'] as List<dynamic>? ?? []).cast<String>(),
        cellCount: json['cell_count'] as int? ?? 0,
        downloadedAt: DateTime.parse(json['downloaded_at'] as String),
        lastSyncedAt: json['last_synced_at'] != null
            ? DateTime.parse(json['last_synced_at'] as String)
            : null,
        sizeBytes: (json['size_bytes'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cells': cells,
        'cell_count': cellCount,
        'downloaded_at': downloadedAt.toIso8601String(),
        'last_synced_at': lastSyncedAt?.toIso8601String(),
        'size_bytes': sizeBytes,
      };

  MapPack copyWith({
    String? id,
    String? name,
    List<String>? cells,
    int? cellCount,
    DateTime? downloadedAt,
    DateTime? lastSyncedAt,
    double? sizeBytes,
  }) =>
      MapPack(
        id: id ?? this.id,
        name: name ?? this.name,
        cells: cells ?? this.cells,
        cellCount: cellCount ?? this.cellCount,
        downloadedAt: downloadedAt ?? this.downloadedAt,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        sizeBytes: sizeBytes ?? this.sizeBytes,
      );
}

/// Outbox record type enum
enum OutboxType {
  placeSuggest,
  placeProposal,
  reviewCreate,
  reviewUpdate,
  priceReport,
  reportCreate,
  reportVote,
  flagCreate,
}

/// Outbox status enum
enum OutboxStatus { pending, accepted, rejected }

/// Outbox model for queued writes
class MapOutboxRecord {
  final int? id;
  final OutboxType type;
  final Map<String, dynamic> payload;
  final String clientId;
  final OutboxStatus status;
  final String? rejectCode;
  final DateTime createdAt;
  final DateTime? syncedAt;

  const MapOutboxRecord({
    this.id,
    required this.type,
    required this.payload,
    required this.clientId,
    required this.status,
    this.rejectCode,
    required this.createdAt,
    this.syncedAt,
  });

  factory MapOutboxRecord.fromJson(Map<String, dynamic> json) => MapOutboxRecord(
        id: json['id'] as int?,
        type: OutboxType.values.byName(json['type'] as String),
        payload: json['payload'] as Map<String, dynamic>,
        clientId: json['client_id'] as String,
        status: OutboxStatus.values.byName(json['status'] as String),
        rejectCode: json['reject_code'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        syncedAt: json['synced_at'] != null
            ? DateTime.parse(json['synced_at'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'type': type.name,
        'payload': payload,
        'client_id': clientId,
        'status': status.name,
        'reject_code': rejectCode,
        'created_at': createdAt.toIso8601String(),
        'synced_at': syncedAt?.toIso8601String(),
      };

  MapOutboxRecord copyWith({
    int? id,
    OutboxType? type,
    Map<String, dynamic>? payload,
    String? clientId,
    OutboxStatus? status,
    String? rejectCode,
    DateTime? createdAt,
    DateTime? syncedAt,
  }) =>
      MapOutboxRecord(
        id: id ?? this.id,
        type: type ?? this.type,
        payload: payload ?? this.payload,
        clientId: clientId ?? this.clientId,
        status: status ?? this.status,
        rejectCode: rejectCode ?? this.rejectCode,
        createdAt: createdAt ?? this.createdAt,
        syncedAt: syncedAt ?? this.syncedAt,
      );
}

/// Fuel price report model
class MapFuelPriceReport {
  final String id;
  final String placeId;
  final String fuelType;
  final double price;
  final String currency;
  final String reportedBy;
  final DateTime reportedAt;
  final String clientId;
  final DateTime serverUpdatedAt;

  const MapFuelPriceReport({
    required this.id,
    required this.placeId,
    required this.fuelType,
    required this.price,
    required this.currency,
    required this.reportedBy,
    required this.reportedAt,
    required this.clientId,
    required this.serverUpdatedAt,
  });

  factory MapFuelPriceReport.fromJson(Map<String, dynamic> json) => MapFuelPriceReport(
        id: json['id'] as String,
        placeId: json['place'] as String? ?? json['place_id'] as String,
        fuelType: json['fuel_type'] as String,
        price: (json['price'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'USD',
        reportedBy: json['reported_by'] as String,
        reportedAt: DateTime.parse(json['reported_at'] as String),
        clientId: json['client_id'] as String,
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'place': placeId,
        'fuel_type': fuelType,
        'price': price,
        'currency': currency,
        'reported_by': reportedBy,
        'reported_at': reportedAt.toIso8601String(),
        'client_id': clientId,
        'server_updated_at': serverUpdatedAt.toIso8601String(),
      };
}

/// Place edit proposal model
class MapPlaceEditProposal {
  final String id;
  final String placeId;
  final String proposedBy;
  final Map<String, dynamic> changes;
  final String status; // pending, accepted, rejected
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reason;
  final String clientId;
  final DateTime serverUpdatedAt;

  const MapPlaceEditProposal({
    required this.id,
    required this.placeId,
    required this.proposedBy,
    required this.changes,
    required this.status,
    this.reviewedBy,
    this.reviewedAt,
    this.reason,
    required this.clientId,
    required this.serverUpdatedAt,
  });

  factory MapPlaceEditProposal.fromJson(Map<String, dynamic> json) => MapPlaceEditProposal(
        id: json['id'] as String,
        placeId: json['place'] as String? ?? json['place_id'] as String,
        proposedBy: json['proposed_by'] as String,
        changes: json['changes'] as Map<String, dynamic>,
        status: json['status'] as String,
        reviewedBy: json['reviewed_by'] as String?,
        reviewedAt: json['reviewed_at'] != null
            ? DateTime.parse(json['reviewed_at'] as String)
            : null,
        reason: json['reason'] as String?,
        clientId: json['client_id'] as String,
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'place': placeId,
        'proposed_by': proposedBy,
        'changes': changes,
        'status': status,
        'reviewed_by': reviewedBy,
        'reviewed_at': reviewedAt?.toIso8601String(),
        'reason': reason,
        'client_id': clientId,
        'server_updated_at': serverUpdatedAt.toIso8601String(),
      };
}