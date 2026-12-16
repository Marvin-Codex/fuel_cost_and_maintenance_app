import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/place.dart';
import '../domain/review.dart';
import '../domain/report.dart';
import '../domain/fuel_price.dart' as fuel_price;
import '../domain/specialization.dart';
import '../domain/place_edit_proposal.dart' as place_edit_proposal;

/// API client for community map endpoints
class MapApiClient {
  final String baseUrl;
  final Future<String?> Function() getAuthToken;

  MapApiClient({
    required this.baseUrl,
    required this.getAuthToken,
  });

  // ============================================================
  // PRIVATE HELPERS
  // ============================================================

  Future<Map<String, String>> _headers() async {
    final token = await getAuthToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  T _handleResponse<T>(http.Response response, T Function(dynamic) parser) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return parser(null);
      return parser(jsonDecode(response.body));
    }

    // Handle error responses
    final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
    final code = body['code'] ?? 'UNKNOWN_ERROR';
    final detail = body['detail'] ?? 'Request failed with status ${response.statusCode}';
    throw MapApiException(code: code, detail: detail, statusCode: response.statusCode);
  }

  List<T> _parseList<T>(dynamic data, T Function(dynamic) parser) {
    if (data is List) {
      return data.map(parser).toList();
    }
    // Handle paginated response
    if (data is Map && data['results'] is List) {
      return (data['results'] as List).map(parser).toList();
    }
    return [];
  }

  // ============================================================
  // CATEGORIES
  // ============================================================

  Future<List<MapCategory>> getCategories() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/categories/'),
      headers: await _headers(),
    );
    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapCategory.fromJson(json as Map<String, dynamic>)));
  }

  // ============================================================
  // SPECIALIZATIONS
  // ============================================================

  Future<List<MapSpecialization>> getSpecializations(String categoryId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/categories/$categoryId/specializations/'),
      headers: await _headers(),
    );
    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapSpecialization.fromJson(json as Map<String, dynamic>)));
  }

  Future<List<MapSpecialization>> getAllSpecializations() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/specializations/'),
      headers: await _headers(),
    );
    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapSpecialization.fromJson(json as Map<String, dynamic>)));
  }

  // ============================================================
  // PLACES
  // ============================================================

  Future<List<MapPlace>> getPlacesNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? categoryIds,
    List<String>? specializationIds,
  }) async {
    final queryParams = <String, String>{
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius_km': radiusKm.toString(),
    };
    if (categoryIds != null && categoryIds.isNotEmpty) {
      queryParams['categories'] = categoryIds.join(',');
    }
    if (specializationIds != null && specializationIds.isNotEmpty) {
      queryParams['specializations'] = specializationIds.join(',');
    }

    final uri = Uri.parse('$baseUrl/api/v1/map/places/nearby/').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await _headers());

    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapPlace.fromJson(json as Map<String, dynamic>)));
  }

  Future<MapPlace?> getPlaceById(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/places/$id/'),
      headers: await _headers(),
    );

    if (response.statusCode == 404) return null;
    return _handleResponse(response, (data) =>
        data != null ? MapPlace.fromJson(data as Map<String, dynamic>) : null);
  }

  Future<MapPlace> suggestPlace(MapPlace place) async {
    final body = jsonEncode({
      'category_id': place.category.id,
      'specialization_ids': place.specializations.map((s) => s.id).toList(),
      'name': place.name,
      'description': place.description,
      'lat': place.location.latitude,
      'lng': place.location.longitude,
      'address_text': place.addressText,
      'phone': place.phone,
      'whatsapp': place.whatsapp,
      'email': place.email,
      'hours': place.hours,
      'attributes': place.attributes,
      'client_id': place.id,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/places/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        MapPlace.fromJson(data as Map<String, dynamic>));
  }

  Future<place_edit_proposal.MapPlaceEditProposal> proposePlaceEdit(
    String placeId,
    Map<String, dynamic> changes,
    String clientId,
  ) async {
    final body = jsonEncode({
      'changes': changes,
      'client_id': clientId,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/places/$placeId/propose/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        place_edit_proposal.MapPlaceEditProposal.fromJson(data as Map<String, dynamic>));
  }

  // ============================================================
  // REVIEWS
  // ============================================================

  Future<List<MapReview>> getReviewsForPlace(
    String placeId, {
    ReviewStatus? status,
    int limit = 20,
    int offset = 0,
  }) async {
    final queryParams = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
    };
    if (status != null) {
      queryParams['status'] = status.name;
    }

    final uri = Uri.parse('$baseUrl/api/v1/map/places/$placeId/reviews/')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await _headers());

    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapReview.fromJson(json as Map<String, dynamic>)));
  }

  Future<MapReview> createReview(MapReview review) async {
    final body = jsonEncode({
      'place': review.placeId,
      'rating': review.rating,
      'review_text': review.reviewText,
      'visited_verified': review.visitedVerified,
      'client_id': review.clientId,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/reviews/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        MapReview.fromJson(data as Map<String, dynamic>));
  }

  Future<MapReview> updateReview(MapReview review) async {
    final body = jsonEncode({
      'rating': review.rating,
      'review_text': review.reviewText,
      'visited_verified': review.visitedVerified,
    });

    final response = await http.patch(
      Uri.parse('$baseUrl/api/v1/map/reviews/${review.id}/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        MapReview.fromJson(data as Map<String, dynamic>));
  }

  Future<void> voteReviewHelpful(String reviewId, bool helpful) async {
    final body = jsonEncode({'helpful': helpful});

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/reviews/$reviewId/helpful/'),
      headers: await _headers(),
      body: body,
    );
    _handleResponse(response, (data) => null);
  }

  // ============================================================
  // FUEL PRICES
  // ============================================================

  Future<List<fuel_price.MapFuelPriceReport>> getPriceReportsForPlace(String placeId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/places/$placeId/prices/'),
      headers: await _headers(),
    );
    return _handleResponse(response, (data) =>
        _parseList(data, (json) => fuel_price.MapFuelPriceReport.fromJson(json as Map<String, dynamic>)));
  }

  Future<fuel_price.MapFuelPriceReport> reportFuelPrice(fuel_price.MapFuelPriceReport report) async {
    final body = jsonEncode({
      'place': report.placeId,
      'fuel_type': report.fuelType,
      'price': report.price,
      'currency': report.currency,
      'client_id': report.clientId,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/places/${report.placeId}/prices/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        fuel_price.MapFuelPriceReport.fromJson(data as Map<String, dynamic>));
  }

  // ============================================================
  // REPORTS
  // ============================================================

  Future<List<MapReport>> getActiveReportsNearby(
    double lat,
    double lng,
    double radiusKm, {
    List<String>? typeKeys,
  }) async {
    final queryParams = <String, String>{
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius_km': radiusKm.toString(),
    };
    if (typeKeys != null && typeKeys.isNotEmpty) {
      queryParams['types'] = typeKeys.join(',');
    }

    final uri = Uri.parse('$baseUrl/api/v1/map/reports/nearby/')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await _headers());

    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapReport.fromJson(json as Map<String, dynamic>)));
  }

  Future<MapReport?> getReportById(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/reports/$id/'),
      headers: await _headers(),
    );

    if (response.statusCode == 404) return null;
    return _handleResponse(response, (data) =>
        data != null ? MapReport.fromJson(data as Map<String, dynamic>) : null);
  }

  Future<MapReport> createReport(MapReport report) async {
    final body = jsonEncode({
      'type': report.type.name,
      'lat': report.location.latitude,
      'lng': report.location.longitude,
      'radius_m': report.radiusM,
      'note': report.note,
      'severity': report.severity,
      'client_id': report.id,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/reports/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        MapReport.fromJson(data as Map<String, dynamic>));
  }

  Future<void> voteReport(String reportId, ReportVoteValue value) async {
    final body = jsonEncode({'value': value.name});

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/reports/$reportId/vote/'),
      headers: await _headers(),
      body: body,
    );
    _handleResponse(response, (data) => null);
  }

  Future<List<MapReportTypeConfig>> getReportTypeConfigs() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/map/reports/types/'),
      headers: await _headers(),
    );
    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapReportTypeConfig.fromJson(json as Map<String, dynamic>)));
  }

  // ============================================================
  // FLAGS
  // ============================================================

  Future<MapFlag> flagContent({
    required FlagTargetType targetType,
    required String targetId,
    required FlagReason reason,
    required String note,
  }) async {
    final body = jsonEncode({
      'target_type': targetType.name,
      'target_id': targetId,
      'reason': reason.name,
      'note': note,
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/flags/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) =>
        MapFlag.fromJson(data as Map<String, dynamic>));
  }

  // ============================================================
  // MAP PACKS (OFFLINE SYNC)
  // ============================================================

  Future<List<MapPlace>> getPlacesForCells(List<String> cells) async {
    final body = jsonEncode({'cells': cells});

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/places/sync/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) {
      // Sync response has 'places' and 'tombstones'
      if (data is Map && data['places'] is List) {
        return _parseList(data['places'], (json) => MapPlace.fromJson(json as Map<String, dynamic>));
      }
      return [];
    });
  }

  Future<List<MapPlace>> getPlacesForCellsSince(List<String> cells, DateTime since) async {
    final body = jsonEncode({
      'cells': cells,
      'since': since.toIso8601String(),
    });

    final response = await http.post(
      Uri.parse('$baseUrl/api/v1/map/places/sync/'),
      headers: await _headers(),
      body: body,
    );
    return _handleResponse(response, (data) {
      if (data is Map && data['places'] is List) {
        return _parseList(data['places'], (json) => MapPlace.fromJson(json as Map<String, dynamic>));
      }
      return [];
    });
  }

  Future<List<MapReport>> getReportsForCells(List<String> cells) async {
    final queryParams = {'cells': cells.join(',')};
    final uri = Uri.parse('$baseUrl/api/v1/map/reports/nearby/')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await _headers());

    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapReport.fromJson(json as Map<String, dynamic>)));
  }

  Future<List<MapReport>> getReportsForCellsSince(List<String> cells, DateTime since) async {
    final queryParams = {
      'cells': cells.join(','),
      'since': since.toIso8601String(),
    };
    final uri = Uri.parse('$baseUrl/api/v1/map/reports/nearby/')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await _headers());

    return _handleResponse(response, (data) =>
        _parseList(data, (json) => MapReport.fromJson(json as Map<String, dynamic>)));
  }
}

/// Exception for API errors
class MapApiException implements Exception {
  final String code;
  final String detail;
  final int statusCode;

  const MapApiException({
    required this.code,
    required this.detail,
    required this.statusCode,
  });

  @override
  String toString() => 'MapApiException($code): $detail (HTTP $statusCode)';
}