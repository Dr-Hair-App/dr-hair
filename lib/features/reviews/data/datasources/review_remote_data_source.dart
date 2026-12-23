import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/api_response_cache.dart';
import '../models/review_model.dart';

class GoogleReviewsPayload {
  final List<ReviewModel> reviews;
  final String? googleMapsUrl;
  final double averageRating;

  const GoogleReviewsPayload({
    required this.reviews,
    this.googleMapsUrl,
    this.averageRating = 4.8,
  });

  factory GoogleReviewsPayload.empty() =>
      const GoogleReviewsPayload(reviews: []);
}

class _ReviewCacheEntry {
  final List<ReviewModel> items;
  final DateTime expiresAt;

  _ReviewCacheEntry(this.items, Duration ttl)
    : expiresAt = DateTime.now().add(ttl);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class ReviewRemoteDataSource {
  final Dio _dio;
  final bool _isCustomDio;
  final ApiResponseCache _persistentCache;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static final Map<String, _ReviewCacheEntry> _sharedCache = {};
  final Map<String, _ReviewCacheEntry> _instanceCache = {};

  Map<String, _ReviewCacheEntry> get _cache =>
      _isCustomDio ? _instanceCache : _sharedCache;

  ReviewRemoteDataSource({Dio? dio})
    : _dio = dio ?? DioClient(baseUrl: ApiEndpoints.backendBaseUrl).dio,
      _isCustomDio = dio != null,
      _persistentCache = ApiResponseCache();

  void clear() {
    _instanceCache.clear();
    _sharedCache.clear();
  }

  static void clearCache() {
    _sharedCache.clear();
    ApiResponseCache().clear(namespace: 'reviews');
  }

  Future<List<ReviewModel>> getReviews({
    String? category,
    String? productId,
    int? page,
    bool forceRefresh = false,
  }) async {
    final cleanProductId = productId?.trim() ?? '';
    final key =
        '${category?.trim().toLowerCase() ?? 'all'}|${cleanProductId.toLowerCase()}|${page ?? 1}';
    final cached = _cache[key];
    if (!forceRefresh && cached != null && !cached.isExpired) {
      return cached.items;
    }

    final cacheKey = 'reviews:list:$key';
    List<ReviewModel>? stale;
    DateTime? staleAt;
    if (!_isCustomDio) {
      final record = _persistentCache.read(cacheKey, ttl: _cacheTtl);
      staleAt = record?['saved_at'] as DateTime?;
      final raw = record?['data'];
      if (raw is List) {
        stale = raw
            .whereType<Map>()
            .map(
              (item) => ReviewModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(growable: false);
        if (!forceRefresh && record?['is_fresh'] == true) {
          _cache[key] = _ReviewCacheEntry(stale, _cacheTtl);
          return stale;
        }
      }
    }

    return _persistentCache.singleFlight(cacheKey, () async {
      try {
        final response = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.reviewsGet,
          queryParameters: {
            'review_type': cleanProductId.isNotEmpty ? 'product' : 'doctor',
            if (cleanProductId.isEmpty && category != null && category != 'All')
              'category': category,
            if (cleanProductId.isNotEmpty) 'product_id': cleanProductId,
            'page': page ?? 'home',
          },
          options: Options(extra: const {'silent': true}),
        );

        final data = response.data?['data'];
        final rawList = data is List
            ? data
            : data is Map && data['items'] is List
            ? data['items'] as List
            : null;

        if (rawList == null) {
          throw const FormatException('Review response is invalid.');
        }

        final isProductScopedQuery =
            category?.trim().toLowerCase() == 'product' &&
            cleanProductId.isNotEmpty;
        final items = rawList
            .whereType<Map<String, dynamic>>()
            .map(ReviewModel.fromJson)
            .where(
              (review) =>
                  review.id.isNotEmpty &&
                  review.name.trim().isNotEmpty &&
                  review.rating > 0 &&
                  review.comment.trim().isNotEmpty &&
                  (review.verified || isProductScopedQuery),
            )
            .toList();
        _cache[key] = _ReviewCacheEntry(items, _cacheTtl);
        if (!_isCustomDio) {
          await _persistentCache.write(
            cacheKey,
            items.map((item) => item.toJson()).toList(growable: false),
          );
        }
        return items;
      } catch (_) {
        if (stale != null) {
          _persistentCache.markStale(cacheKey, staleAt);
          return stale;
        }
        rethrow;
      }
    });
  }

  Future<GoogleReviewsPayload> getGoogleReviews({
    bool forceRefresh = false,
  }) async {
    const cacheKey = 'reviews:google:v1';
    if (!forceRefresh && !_isCustomDio) {
      final cached = _persistentCache.read(cacheKey, ttl: _cacheTtl);
      final raw = cached?['data'];
      if (raw is Map && cached?['is_fresh'] == true) {
        return _parseGooglePayload(Map<String, dynamic>.from(raw));
      }
    }
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.googleReviewsGet,
        options: Options(extra: const {'silent': true}),
      );
      final data = response.data?['data'];
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        if (!_isCustomDio) {
          await _persistentCache.write(cacheKey, map);
        }
        return _parseGooglePayload(map);
      }
      return GoogleReviewsPayload.empty();
    } catch (_) {
      if (!_isCustomDio) {
        final stale = _persistentCache.read(cacheKey, ttl: _cacheTtl)?['data'];
        if (stale is Map) {
          return _parseGooglePayload(Map<String, dynamic>.from(stale));
        }
      }
      return GoogleReviewsPayload.empty();
    }
  }

  GoogleReviewsPayload _parseGooglePayload(Map<String, dynamic> map) {
    final rawList = (map['items'] ?? map['reviews']) as List? ?? const [];
    final reviews = rawList
        .whereType<Map>()
        .map((e) => ReviewModel.fromJson(Map<String, dynamic>.from(e)))
        .where((r) => r.name.trim().isNotEmpty && r.comment.trim().isNotEmpty)
        .toList(growable: false);
    final rating = (map['average_rating'] as num?)?.toDouble() ?? 4.8;
    final mapsUrl = map['google_maps_url']?.toString();
    return GoogleReviewsPayload(
      reviews: reviews,
      googleMapsUrl: mapsUrl,
      averageRating: rating,
    );
  }
}
