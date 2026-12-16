/// Edit proposal status enum
enum EditProposalStatus { pending, accepted, rejected }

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

  factory MapPlaceEditProposal.fromJson(Map<String, dynamic> json) =>
      MapPlaceEditProposal(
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