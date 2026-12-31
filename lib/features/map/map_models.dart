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
    this.specializations = const [],
    this.fuelPrices = const [],
    this.photoCount = 0,
    this.coverUrl,
  });

  final int photoCount;
  final String? coverUrl;
  final List<String> specializations;
  final List<FuelPriceInfo> fuelPrices;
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
      specializations: ((json['specializations'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      photoCount: (json['photo_count'] as num?)?.toInt() ?? 0,
      coverUrl: json['cover_url'] as String?,
      fuelPrices: ((json['fuel_prices'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FuelPriceInfo.fromJson)
          .toList(),
    );
  }
}

/// A picture attached to a place or report.
class MediaItem {
  const MediaItem({
    required this.id,
    required this.url,
    required this.thumbUrl,
    required this.status,
    required this.takenOnSite,
    required this.mine,
    this.kind = 'image',
  });

  final String kind;
  bool get isVideo => kind == 'video';
  final String id;
  final String url;
  final String thumbUrl;
  final String status;
  final bool takenOnSite;
  final bool mine;

  bool get pending => status == 'pending';

  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        id: json['id'].toString(),
        url: json['url'] as String? ?? '',
        thumbUrl: json['thumb_url'] as String? ?? json['url'] as String? ?? '',
        status: json['status'] as String? ?? 'approved',
        takenOnSite: json['taken_on_site'] == true,
        mine: json['mine'] == true,
        kind: json['kind'] as String? ?? 'image',
      );
}

class MapReview {
  const MapReview({
    required this.id,
    required this.rating,
    required this.text,
    required this.author,
    this.authorAvatar,
    required this.isMine,
    required this.createdAt,
  });

  final String id;
  final int rating;
  final String text;
  final String author;
  final String? authorAvatar;
  final bool isMine;
  final DateTime? createdAt;

  factory MapReview.fromJson(Map<String, dynamic> json) => MapReview(
        id: json['id'].toString(),
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        text: json['text'] as String? ?? '',
        author: json['author'] as String? ?? '',
        authorAvatar: json['author_avatar'] as String?,
        isMine: json['is_mine'] == true,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      );
}

/// Kinds mirror the server's RoadReport.Kind values.
class ReportKind {
  const ReportKind(this.value, this.label, this.color, this.icon);
  final String value;
  final String label;
  final Color color;
  final IconData icon;
}

const reportKinds = <ReportKind>[
  ReportKind('accident', 'Accident', Color(0xFFDC2626), Icons.car_crash_rounded),
  ReportKind('police', 'Police checkpoint', Color(0xFF2563EB), Icons.local_police_rounded),
  ReportKind('roadblock', 'Road closed', Color(0xFF7C3AED), Icons.block_rounded),
  ReportKind('traffic', 'Heavy traffic', Color(0xFFEA580C), Icons.traffic_rounded),
  ReportKind('pothole', 'Pothole / bad road', Color(0xFFA16207), Icons.warning_amber_rounded),
  ReportKind('flood', 'Flooding', Color(0xFF0891B2), Icons.water_rounded),
  ReportKind('breakdown', 'Broken-down vehicle', Color(0xFF64748B), Icons.build_circle_rounded),
  ReportKind('hazard', 'Other hazard', Color(0xFFD97706), Icons.report_problem_rounded),
  ReportKind('theft', 'Theft hotspot', Color(0xFFBE123C), Icons.lock_open_rounded),
  ReportKind('robbery', 'Robbery / hijacking', Color(0xFF9F1239), Icons.gpp_bad_rounded),
  ReportKind('unsafe', 'Unsafe area', Color(0xFFB91C1C), Icons.dangerous_rounded),
  ReportKind('suspicious', 'Suspicious activity', Color(0xFFC2410C), Icons.visibility_rounded),
];

ReportKind reportKindFor(String value) => reportKinds.firstWhere(
      (k) => k.value == value,
      orElse: () => reportKinds.firstWhere((k) => k.value == 'hazard'),
    );

class RoadReport {
  const RoadReport({
    required this.id,
    required this.kind,
    required this.note,
    required this.point,
    required this.confirmCount,
    required this.clearCount,
    required this.expiresAt,
    required this.isMine,
    this.myVote,
    this.distanceM,
    this.submittedBy,
    this.zoneRadiusM,
  });

  /// Danger zones (theft, robbery, ...) cover an area of this many metres around the point.
  final int? zoneRadiusM;
  final String id;
  final String kind;
  final String note;
  final LatLng point;
  final int confirmCount;
  final int clearCount;
  final DateTime? expiresAt;
  final bool isMine;
  final String? myVote;
  final int? distanceM;
  final String? submittedBy;

  ReportKind get info => reportKindFor(kind);

  factory RoadReport.fromJson(Map<String, dynamic> json) => RoadReport(
        id: json['id'].toString(),
        zoneRadiusM: (json['zone_radius_m'] as num?)?.toInt(),
        kind: (json['kind'] ?? 'hazard').toString(),
        note: (json['note'] ?? '').toString(),
        point: LatLng(_toDouble(json['latitude']), _toDouble(json['longitude'])),
        confirmCount: (json['confirm_count'] as num?)?.toInt() ?? 0,
        clearCount: (json['clear_count'] as num?)?.toInt() ?? 0,
        expiresAt: DateTime.tryParse((json['expires_at'] ?? '').toString()),
        isMine: json['is_mine'] == true,
        myVote: json['my_vote'] as String?,
        distanceM: (json['distance_m'] as num?)?.toInt(),
        submittedBy: json['submitted_by'] as String?,
      );
}

const flagReasons = <(String, String)>[
  ('spam', 'Spam or fake'),
  ('wrong_info', 'Wrong information'),
  ('closed', 'Closed or no longer exists'),
  ('offensive', 'Offensive'),
  ('duplicate', 'Duplicate'),
  ('other', 'Other'),
];

/// A flag as moderators see it (the queue endpoint is staff-only).
class ModFlag {
  const ModFlag({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reasonLabel,
    required this.note,
    required this.reportedBy,
    required this.flagCount,
    required this.targetExists,
    required this.targetLabel,
    required this.targetText,
  });

  final String id;
  final String targetType;
  final String targetId;
  final String reasonLabel;
  final String note;
  final String reportedBy;
  final int flagCount;
  final bool targetExists;
  final String targetLabel;
  final String targetText;

  factory ModFlag.fromJson(Map<String, dynamic> json) {
    final target = (json['target'] as Map?)?.cast<String, dynamic>() ?? const {};
    final text = (target['text'] ?? target['description'] ?? target['note'] ?? '').toString();
    return ModFlag(
      id: json['id'].toString(),
      targetType: (json['target_type'] ?? '').toString(),
      targetId: (json['target_id'] ?? '').toString(),
      reasonLabel: (json['reason_label'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      reportedBy: (json['reported_by'] ?? '').toString(),
      flagCount: (json['flag_count'] as num?)?.toInt() ?? 1,
      targetExists: target['exists'] == true,
      targetLabel: (target['label'] ?? '').toString(),
      targetText: text,
    );
  }
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.actorName,
    required this.action,
    required this.targetLabel,
    required this.createdAt,
  });

  final String id;
  final String actorName;
  final String action;
  final String targetLabel;
  final DateTime? createdAt;

  factory AuditEntry.fromJson(Map<String, dynamic> json) => AuditEntry(
        id: json['id'].toString(),
        actorName: (json['actor_name'] ?? '').toString(),
        action: (json['action'] ?? '').toString(),
        targetLabel: (json['target_label'] ?? '').toString(),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
      );
}

class Specialization {
  const Specialization(this.slug, this.name);
  final String slug;
  final String name;

  factory Specialization.fromJson(Map<String, dynamic> json) =>
      Specialization(json['slug'].toString(), (json['name'] ?? '').toString());
}

const fuelTypes = <(String, String)>[
  ('petrol', 'Petrol'),
  ('diesel', 'Diesel'),
  ('kerosene', 'Kerosene'),
];

class FuelPriceInfo {
  const FuelPriceInfo({
    required this.fuelType,
    required this.priceUgx,
    required this.reports,
    required this.updatedAt,
  });

  final String fuelType;
  final int priceUgx;
  final int reports;
  final DateTime? updatedAt;

  String get label => fuelTypes
      .firstWhere((t) => t.$1 == fuelType, orElse: () => (fuelType, fuelType))
      .$2;

  factory FuelPriceInfo.fromJson(Map<String, dynamic> json) => FuelPriceInfo(
        fuelType: (json['fuel_type'] ?? '').toString(),
        priceUgx: (json['price_ugx'] as num?)?.toInt() ?? 0,
        reports: (json['reports'] as num?)?.toInt() ?? 1,
        updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
      );
}

/// A user's suggested change to a place, as moderators see it.
class ModEdit {
  const ModEdit({
    required this.id,
    required this.placeName,
    required this.proposedBy,
    required this.note,
    required this.changes,
    required this.current,
  });

  final String id;
  final String placeName;
  final String proposedBy;
  final String note;
  final Map<String, dynamic> changes;
  final Map<String, dynamic> current;

  factory ModEdit.fromJson(Map<String, dynamic> json) => ModEdit(
        id: json['id'].toString(),
        placeName: (json['place_name'] ?? '').toString(),
        proposedBy: (json['proposed_by_name'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
        changes: (json['changes'] as Map?)?.cast<String, dynamic>() ?? const {},
        current: (json['current'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

/// One place-search suggestion for trip planning: a community place or an OpenStreetMap hit.
class PlaceHit {
  const PlaceHit({
    required this.source,
    required this.primary,
    required this.secondary,
    required this.kind,
    required this.point,
  });

  final String source; // 'community' or 'osm'
  final String primary;
  final String secondary;
  final String kind;
  final LatLng point;

  bool get isCommunity => source == 'community';

  /// Short text for the field once picked: "Name" or "Name, Area".
  String get shortLabel {
    final area = secondary.split(' · ').first.trim();
    return isCommunity || area.isEmpty ? primary : '$primary, $area';
  }

  static PlaceHit? tryParse(Map<String, dynamic> json) {
    final lat = (json['lat'] as num?)?.toDouble();
    final lng = (json['lng'] as num?)?.toDouble();
    final primary = (json['primary'] ?? '').toString();
    if (lat == null || lng == null || primary.isEmpty) return null;
    return PlaceHit(
      source: (json['source'] ?? 'osm').toString(),
      primary: primary,
      secondary: (json['secondary'] ?? '').toString(),
      kind: (json['kind'] ?? '').toString(),
      point: LatLng(lat, lng),
    );
  }
}
