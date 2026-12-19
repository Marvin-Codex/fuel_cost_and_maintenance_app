import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

double _toDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

Color _parseColor(String? hex) {
  final raw = (hex ?? '').replaceFirst('#', '');
  if (raw.length == 6 || raw.length == 8) {
    final value = int.tryParse(raw.length == 6 ? 'FF$raw' : raw, radix: 16);
    if (value != null) return Color(value);
  }
  return const Color(0xFF0C5B55);
}

/// Server icon names (Material icon names) -> icons we ship. Unknown names fall back to a pin.
IconData placeIconFor(String? name) => switch (name) {
      'build' => Icons.build_rounded,
      'local_gas_station' => Icons.local_gas_station_rounded,
      'ev_station' => Icons.ev_station_rounded,
      'battery_charging_full' => Icons.battery_charging_full_rounded,
      'tire_repair' => Icons.tire_repair_rounded,
      'local_car_wash' => Icons.local_car_wash_rounded,
      'local_parking' => Icons.local_parking_rounded,
      'hotel' => Icons.hotel_rounded,
      _ => Icons.place_rounded,
    };

class MapCategory {
  const MapCategory({
    required this.slug,
    required this.name,
    required this.icon,
    required this.color,
  });

  final String slug;
  final String name;
  final IconData icon;
  final Color color;

  factory MapCategory.fromJson(Map<String, dynamic> json) => MapCategory(
        slug: json['slug'] as String? ?? '',
        name: json['name'] as String? ?? '',
        icon: placeIconFor(json['icon'] as String?),
        color: _parseColor(json['color'] as String?),
      );
}

class MyReview {
  const MyReview({required this.rating, required this.text});
  final int rating;
  final String text;
}

class MapPlace {
  const MapPlace({
    required this.id,
    required this.categorySlug,
    required this.categoryName,
    required this.icon,
    required this.color,
    required this.name,
    required this.description,
    required this.point,
    required this.addressText,
    required this.phone,
    required this.whatsapp,
    required this.status,
    required this.verified,
    required this.ratingAvg,
    required this.ratingCount,
    required this.distanceM,
    required this.myReview,
    required this.submittedBy,
    required this.createdAt,
  });

  final String id;
  final String categorySlug;
  final String categoryName;
  final IconData icon;
  final Color color;
  final String name;
  final String description;
  final LatLng point;
  final String addressText;
  final String phone;
  final String whatsapp;
  final String status;
  final bool verified;
  final double ratingAvg;
  final int ratingCount;
  final int? distanceM;
  final MyReview? myReview;

  /// Only ever filled by the server for moderators; null for everyone else.
  final String? submittedBy;
  final DateTime? createdAt;

  bool get isApproved => status == 'approved';

  factory MapPlace.fromJson(Map<String, dynamic> json) {
    final mine = json['my_review'];
    return MapPlace(
      id: json['id'].toString(),
      categorySlug: json['category'] as String? ?? '',
      categoryName: json['category_name'] as String? ?? '',
      icon: placeIconFor(json['category_icon'] as String?),
      color: _parseColor(json['category_color'] as String?),
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      point: LatLng(_toDouble(json['latitude']), _toDouble(json['longitude'])),
      addressText: json['address_text'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      whatsapp: json['whatsapp'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      verified: json['verified'] == true,
      ratingAvg: _toDouble(json['rating_avg']),
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      distanceM: (json['distance_m'] as num?)?.toInt(),
      myReview: mine is Map<String, dynamic>
          ? MyReview(
              rating: (mine['rating'] as num?)?.toInt() ?? 0,
              text: mine['text'] as String? ?? '',
            )
          : null,
      submittedBy: json['submitted_by'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
    );
  }
}

class MapReview {
  const MapReview({
    required this.id,
    required this.rating,
    required this.text,
    required this.author,
    required this.isMine,
    required this.createdAt,
  });

  final String id;
  final int rating;
  final String text;
  final String author;
  final bool isMine;
  final DateTime? createdAt;

  factory MapReview.fromJson(Map<String, dynamic> json) => MapReview(
        id: json['id'].toString(),
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        text: json['text'] as String? ?? '',
        author: json['author'] as String? ?? '',
        isMine: json['is_mine'] == true,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      );
}
