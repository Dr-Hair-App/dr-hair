import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/api_response_cache.dart';

class ContentItem {
  final String id;
  final String type;
  final String title;
  final String subtitle;
  final String content;
  final String imageUrl;
  final String actionUrl;
  final String placement;
  final String status;
  final Map<String, dynamic> metadata;
  final String? approvedBy;

  const ContentItem({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle = '',
    this.content = '',
    this.imageUrl = '',
    this.actionUrl = '',
    this.placement = 'home',
    this.status = 'published',
    this.metadata = const {},
    this.approvedBy,
  });

  factory ContentItem.fromJson(Map<String, dynamic> json) {
    final prov = json['provenance'] is Map
        ? json['provenance'] as Map
        : const {};
    return ContentItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'tip',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      actionUrl: json['actionUrl']?.toString() ?? '',
      placement: json['placement']?.toString() ?? 'home',
      status: json['status']?.toString() ?? 'published',
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const <String, dynamic>{},
      approvedBy: prov['approved_by']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'subtitle': subtitle,
    'content': content,
    'imageUrl': imageUrl,
    'actionUrl': actionUrl,
    'placement': placement,
    'status': status,
    'metadata': metadata,
    if (approvedBy != null) 'provenance': {'approved_by': approvedBy},
  };
}

class _ContentCacheEntry {
  final List<ContentItem> items;
  final DateTime expiresAt;

  _ContentCacheEntry(this.items, Duration ttl)
    : expiresAt = DateTime.now().add(ttl);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class ContentApi {
  final Dio _dio;
  final bool _usePersistentCache;
  final ApiResponseCache _persistentCache;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static final Map<String, _ContentCacheEntry> _cache = {};

  ContentApi({Dio? dio})
    : _dio = dio ?? DioClient(baseUrl: ApiEndpoints.backendBaseUrl).dio,
      _usePersistentCache = dio == null,
      _persistentCache = ApiResponseCache();

  static void clearCache() {
    _cache.clear();
    ApiResponseCache().clear(namespace: 'home_content');
  }

  /// Returns the versioned shared homepage payload. `null` means this surface
  /// has not been published yet, so an older app can keep using the legacy
  /// content feed during rollout. A published empty layout returns an empty list.
  Future<List<ContentItem>?> getPublishedHomeContent({
    required String platform,
    String surface = 'mobile_home',
    String locale = 'en-IN',
    bool forceRefresh = false,
  }) async {
    final memKey = 'home|$platform|$surface|$locale';
    final cached = _cache[memKey];
    if (!forceRefresh && cached != null && !cached.isExpired) {
      return cached.items;
    }

    final persistentKey = 'home_content:home:$platform:$surface:$locale';
    List<ContentItem>? stale;
    if (_usePersistentCache) {
      final record = _persistentCache.read(persistentKey, ttl: _cacheTtl);
      final raw = record?['data'];
      if (raw is List) {
        stale = raw
            .whereType<Map>()
            .map((e) => ContentItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
        if (!forceRefresh && record?['is_fresh'] == true) {
          _cache[memKey] = _ContentCacheEntry(stale, _cacheTtl);
          return stale;
        }
      }
    }

    try {
      final response = await _dio.get(
        '${ApiEndpoints.content}/home',
        queryParameters: {
          'platform': platform,
          'surface': surface,
          'locale': locale,
        },
        options: forceRefresh
            ? Options(headers: const {'Cache-Control': 'no-cache'})
            : null,
      );
      final envelope = response.data;
      final payload = envelope is Map && envelope['data'] is Map
          ? Map<String, dynamic>.from(envelope['data'] as Map)
          : const <String, dynamic>{};
      final revision = int.tryParse(payload['revision']?.toString() ?? '') ?? 0;
      if (revision <= 0) return null;
      final sections = payload['sections'] is List
          ? payload['sections'] as List
          : const [];
      final items = <ContentItem>[];
      for (final value in sections) {
        if (value is! Map) continue;
        final section = Map<String, dynamic>.from(value);
        final sectionType = section['type']?.toString() ?? '';
        final sectionItems = section['items'] is List
            ? section['items'] as List
            : const [];
        for (final entry in sectionItems) {
          if (entry is! Map) continue;
          final item = Map<String, dynamic>.from(entry);
          item.putIfAbsent('type', () => sectionType);
          items.add(ContentItem.fromJson(item));
        }
      }
      final resolved = items.isEmpty
          ? const [
              ContentItem(
                id: '__empty_home_layout__',
                type: '__empty_home_layout__',
                title: '',
              ),
            ]
          : items;
      _cache[memKey] = _ContentCacheEntry(resolved, _cacheTtl);
      if (_usePersistentCache) {
        await _persistentCache.write(
          persistentKey,
          resolved
              .map(
                (item) => {
                  'id': item.id,
                  'type': item.type,
                  'title': item.title,
                  'subtitle': item.subtitle,
                  'content': item.content,
                  'imageUrl': item.imageUrl,
                  'actionUrl': item.actionUrl,
                  'placement': item.placement,
                  'status': item.status,
                  'metadata': item.metadata,
                  if (item.approvedBy != null) 'approvedBy': item.approvedBy,
                },
              )
              .toList(growable: false),
        );
      }
      return resolved;
    } catch (_) {
      if (stale != null) return stale;
      rethrow;
    }
  }

  Future<List<ContentItem>> getPublishedContent({
    String? type,
    List<String>? types,
    String? placement,
    int? limit,
    String? platform,
    bool forceRefresh = false,
  }) async {
    final normalizedTypes = types == null
        ? ''
        : (types.map((value) => value.trim().toLowerCase()).toList()..sort())
              .join(',');
    final key =
        '${type?.trim().toLowerCase() ?? normalizedTypes}|${placement?.trim().toLowerCase() ?? 'all'}|${limit ?? 'default'}|${platform ?? 'all'}';
    if (!forceRefresh) {
      final cached = _cache[key];
      if (cached != null && !cached.isExpired) {
        return cached.items;
      }
    }

    final persistentKey = 'home_content:$key';
    List<ContentItem>? staleItems;
    DateTime? staleAt;
    if (_usePersistentCache) {
      final cached = _persistentCache.read(persistentKey, ttl: _cacheTtl);
      staleAt = cached?['saved_at'] as DateTime?;
      if (cached != null) {
        final raw = cached['data'];
        if (raw is List) {
          staleItems = raw
              .whereType<Map>()
              .map(
                (item) => ContentItem.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false);
          if (cached['is_fresh'] == true && !forceRefresh) {
            _cache[key] = _ContentCacheEntry(staleItems, _cacheTtl);
            return staleItems;
          }
        }
      }
    }

    return _persistentCache.singleFlight(persistentKey, () async {
      try {
        final items = await _fetchPublishedContent(
          type: type,
          types: types,
          placement: placement,
          limit: limit,
          platform: platform,
        );
        _cache[key] = _ContentCacheEntry(items, _cacheTtl);
        if (_usePersistentCache) {
          await _persistentCache.write(
            persistentKey,
            items.map((item) => item.toJson()).toList(growable: false),
          );
        }
        return items;
      } catch (_) {
        if (staleItems != null) {
          _persistentCache.markStale(persistentKey, staleAt);
        }
        return staleItems ?? const <ContentItem>[];
      }
    });
  }

  Future<List<ContentItem>> _fetchPublishedContent({
    String? type,
    List<String>? types,
    String? placement,
    int? limit,
    String? platform,
  }) async {
    final queryParams = <String, dynamic>{};
    if (type != null) queryParams['type'] = type;
    if (types != null && types.isNotEmpty) {
      queryParams['types'] = types.join(',');
    }
    if (placement != null) queryParams['placement'] = placement;
    if (limit != null) queryParams['limit'] = limit;
    if (platform != null) queryParams['platform'] = platform;

    try {
      final response = await _dio.get(
        ApiEndpoints.content,
        queryParameters: queryParams,
      );

      final data = response.data;
      final rawItems = data is Map && data['data'] is List
          ? data['data'] as List
          : data is List
          ? data
          : const [];

      final items = rawItems
          .whereType<Map<String, dynamic>>()
          .map(ContentItem.fromJson)
          .toList();
      return items;
    } catch (_) {
      rethrow;
    }
  }
}
