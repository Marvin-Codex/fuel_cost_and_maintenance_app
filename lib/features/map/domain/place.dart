import 'package:latlong2/latlong.dart';

/// Category of a place (mechanic, fuel, ev_charging, battery_swap, lodging)
class MapCategory {
  final String id;
  final String name;
  final String icon;
  final String color;
  final Map<String, dynamic> attributeSchema;
  final bool isActive;
  final int sortOrder;

  const MapCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.attributeSchema,
    required this.isActive,
    required this.sortOrder,
  });

  factory MapCategory.fromJson(Map<String, dynamic> json) => MapCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String,
        color: json['color'] as String,
        attributeSchema: json['attribute_schema'] as Map<String, dynamic>? ?? {},
        isActive: json['is_active'] as bool? ?? true,
        sortOrder: json['sort_order'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'attribute_schema': attributeSchema,
        'is_active': isActive,
        'sort_order': sortOrder,
      };
}

/// Specialization scoped to a category (e.g., 'engine' under 'mechanic')
class MapSpecialization {
  final String id;
  final String categoryId;
  final String name;
  final String description;
  final bool isActive;

  const MapSpecialization({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.isActive,
  });

  factory MapSpecialization.fromJson(Map<String, dynamic> json) => MapSpecialization(
        id: json['id'] as String,
        categoryId: json['category'] as String? ?? json['category_id'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': categoryId,
        'name': name,
        'description': description,
        'is_active': isActive,
      };
}

/// Place status enum
enum PlaceStatus { pending, approved, hidden }

/// Source of place data
enum PlaceSource { osm, ocm, staff, user }

/// Place model
class MapPlace {
  final String id;
  final MapCategory category;
  final List<MapSpecialization> specializations;
  final String name;
  final String description;
  final LatLng location;
  final String? addressText;
  final String? phone;
  final String? whatsapp;
  final String? email;
  final Map<String, dynamic> hours;
  final Map<String, dynamic> attributes;
  final PlaceSource source;
  final String? externalId;
  final PlaceStatus status;
  final bool verified;
  final double ratingAvg;
  final int ratingCount;
  final String? createdBy;
  final DateTime serverUpdatedAt;
  final DateTime? deletedAt;
  final String? geohash;
  final double? distance; // computed by nearby query

  const MapPlace({
    required this.id,
    required this.category,
    required this.specializations,
    required this.name,
    required this.description,
    required this.location,
    this.addressText,
    this.phone,
    this.whatsapp,
    this.email,
    required this.hours,
    required this.attributes,
    required this.source,
    this.externalId,
    required this.status,
    required this.verified,
    required this.ratingAvg,
    required this.ratingCount,
    this.createdBy,
    required this.serverUpdatedAt,
    this.deletedAt,
    this.geohash,
    this.distance,
  });

  factory MapPlace.fromJson(Map<String, dynamic> json) => MapPlace(
        id: json['id'] as String,
        category: MapCategory.fromJson(json['category'] as Map<String, dynamic>),
        specializations: (json['specializations'] as List<dynamic>? ?? [])
            .map((e) => MapSpecialization.fromJson(e as Map<String, dynamic>))
            .toList(),
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        location: LatLng(
          (json['lat'] as num?)?.toDouble() ?? (json['latitude'] as num).toDouble(),
          (json['lng'] as num?)?.toDouble() ?? (json['longitude'] as num).toDouble(),
        ),
        addressText: json['address_text'] as String?,
        phone: json['phone'] as String?,
        whatsapp: json['whatsapp'] as String?,
        email: json['email'] as String?,
        hours: json['hours'] as Map<String, dynamic>? ?? {},
        attributes: json['attributes'] as Map<String, dynamic>? ?? {},
        source: PlaceSource.values.byName(json['source'] as String),
        externalId: json['external_id'] as String?,
        status: PlaceStatus.values.byName(json['status'] as String),
        verified: json['verified'] as bool? ?? false,
        ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 0.0,
        ratingCount: json['rating_count'] as int? ?? 0,
        createdBy: json['created_by'] as String?,
        serverUpdatedAt: DateTime.parse(json['server_updated_at'] as String),
        deletedAt: json['deleted_at'] != null
            ? DateTime.parse(json['deleted_at'] as String)
            : null,
        geohash: json['geohash'] as String?,
        distance: (json['distance'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.toJson(),
        'specializations': specializations.map((e) => e.toJson()).toList(),
        'name': name,
        'description': description,
        'lat': location.latitude,
        'lng': location.longitude,
        'address_text': addressText,
        'phone': phone,
        'whatsapp': whatsapp,
        'email': email,
        'hours': hours,
        'attributes': attributes,
        'source': source.name,
        'external_id': externalId,
        'status': status.name,
        'verified': verified,
        'rating_avg': ratingAvg,
        'rating_count': ratingCount,
        'created_by': createdBy,
        'server_updated_at': serverUpdatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
        'geohash': geohash,
        'distance': distance,
      };

  MapPlace copyWith({
    String? id,
    MapCategory? category,
    List<MapSpecialization>? specializations,
    String? name,
    String? description,
    LatLng? location,
    String? addressText,
    String? phone,
    String? whatsapp,
    String? email,
    Map<String, dynamic>? hours,
    Map<String, dynamic>? attributes,
    PlaceSource? source,
    String? externalId,
    PlaceStatus? status,
    bool? verified,
    double? ratingAvg,
    int? ratingCount,
    String? createdBy,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
    String? geohash,
    double? distance,
  }) =>
      MapPlace(
        id: id ?? this.id,
        category: category ?? this.category,
        specializations: specializations ?? this.specializations,
        name: name ?? this.name,
        description: description ?? this.description,
        location: location ?? this.location,
        addressText: addressText ?? this.addressText,
        phone: phone ?? this.phone,
        whatsapp: whatsapp ?? this.whatsapp,
        email: email ?? this.email,
        hours: hours ?? this.hours,
        attributes: attributes ?? this.attributes,
        source: source ?? this.source,
        externalId: externalId ?? this.externalId,
        status: status ?? this.status,
        verified: verified ?? this.verified,
        ratingAvg: ratingAvg ?? this.ratingAvg,
        ratingCount: ratingCount ?? this.ratingCount,
        createdBy: createdBy ?? this.createdBy,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        geohash: geohash ?? this.geohash,
        distance: distance ?? this.distance,
      );
}