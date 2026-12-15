/// Review status enum
enum ReviewStatus { published, pending, hidden }

/// Review model
class MapReview {
  final String id;
  final String placeId;
  final String userId;
  final int rating; // 1..5
  final String reviewText;
  final bool visitedVerified;
  final ReviewStatus status;
  final String clientId;
  final DateTime createdAt;
  final DateTime? editedAt;
  final DateTime serverUpdatedAt;

  const MapReview({
    required this.id,
    required this.placeId,
    required this.userId,
    required this.rating,
    required this.reviewText,
    required this.visitedVerified,
    required this.status,
    required this.clientId,
    required this.createdAt,
    this.editedAt,
    required this.serverUpdatedAt,
  });

  factory MapReview.fromJson(Map<String, dynamic> json) => MapReview(
        id: json['id'] as String,
        placeId: json['place'] as String? ?? json['place_id'] as String,
        userId: json['user'] as String? ?? json['user_id'] as String,
        rating: json['rating'] as int,
        reviewText: json['review_text'] as String? ?? json['text'] as String? ?? '',
        visitedVerified: json['visited_verified'] as bool? ?? false,
        status: ReviewStatus.values.byName(json['status'] as String),
        clientId: json['client_id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        editedAt: json['edited_at'] != null
            ? DateTime.parse(json['edited_at'] as String)
            : null,
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'place': placeId,
        'user': userId,
        'rating': rating,
        'review_text': reviewText,
        'visited_verified': visitedVerified,
        'status': status.name,
        'client_id': clientId,
        'created_at': createdAt.toIso8601String(),
        'edited_at': editedAt?.toIso8601String(),
        'server_updated_at': serverUpdatedAt.toIso8601String(),
      };

  MapReview copyWith({
    String? id,
    String? placeId,
    String? userId,
    int? rating,
    String? reviewText,
    bool? visitedVerified,
    ReviewStatus? status,
    String? clientId,
    DateTime? createdAt,
    DateTime? editedAt,
    DateTime? serverUpdatedAt,
  }) =>
      MapReview(
        id: id ?? this.id,
        placeId: placeId ?? this.placeId,
        userId: userId ?? this.userId,
        rating: rating ?? this.rating,
        reviewText: reviewText ?? this.reviewText,
        visitedVerified: visitedVerified ?? this.visitedVerified,
        status: status ?? this.status,
        clientId: clientId ?? this.clientId,
        createdAt: createdAt ?? this.createdAt,
        editedAt: editedAt ?? this.editedAt,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      );
}

/// Review vote (helpful)
class MapReviewVote {
  final String reviewId;
  final String userId;
  final bool helpful;

  const MapReviewVote({
    required this.reviewId,
    required this.userId,
    required this.helpful,
  });

  factory MapReviewVote.fromJson(Map<String, dynamic> json) => MapReviewVote(
        reviewId: json['review'] as String? ?? json['review_id'] as String,
        userId: json['user'] as String? ?? json['user_id'] as String,
        helpful: json['helpful'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'review': reviewId,
        'user': userId,
        'helpful': helpful,
      };
}