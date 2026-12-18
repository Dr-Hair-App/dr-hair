import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dr_hair/features/home/data/content_api.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingAdapter implements HttpClientAdapter {
  int requestCount = 0;
  String? lastPlatform;
  String? lastSurface;
  String responseJson =
      '{"status":"success","data":[{"id":"tip-1","type":"tip","title":"Daily Scalp Care","placement":"home"}]}';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    lastPlatform = options.queryParameters['platform']?.toString();
    lastSurface = options.queryParameters['surface']?.toString();
    return ResponseBody.fromString(
      responseJson,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('content items retain banner metadata for the app renderer', () {
    final item = ContentItem.fromJson({
      'id': 'banner-1',
      'type': 'banner',
      'title': 'Today only',
      'metadata': {'bannerPlacement': 'Home hero', 'heightPercent': 36},
    });

    expect(item.metadata['bannerPlacement'], 'Home hero');
    expect(item.metadata['heightPercent'], 36);
    expect(ContentItem.fromJson(item.toJson()).metadata, item.metadata);
  });

  setUp(() {
    ContentApi.clearCache();
  });

  tearDown(() {
    ContentApi.clearCache();
  });

  group('ContentApi TTL Caching', () {
    test(
      'sends platform and keeps platform variants in separate cache entries',
      () async {
        final adapter = _CountingAdapter();
        final dio = Dio()..httpClientAdapter = adapter;
        final api = ContentApi(dio: dio);

        await api.getPublishedContent(
          type: 'banner',
          placement: 'home',
          platform: 'ios',
        );
        expect(adapter.lastPlatform, 'ios');
        await api.getPublishedContent(
          type: 'banner',
          placement: 'home',
          platform: 'android',
        );
        expect(adapter.lastPlatform, 'android');
        expect(adapter.requestCount, 2);
      },
    );

    test('getPublishedContent caches tips and faqs in memory and skips repeated network requests', () async {
      final adapter = _CountingAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final api = ContentApi(dio: dio);

      final tips1 = await api.getPublishedContent(
        type: 'tip',
        placement: 'home',
      );
      expect(tips1.length, 1);
      expect(tips1.first.title, 'Daily Scalp Care');
      expect(adapter.requestCount, 1);

      // Second call must return cached items
      final tips2 = await api.getPublishedContent(
        type: 'tip',
        placement: 'home',
      );
      expect(tips2.length, 1);
      expect(tips2.first.title, 'Daily Scalp Care');
      expect(adapter.requestCount, 1); // Zero new network calls!

      // Clear cache triggers new network request
      ContentApi.clearCache();
      final tips3 = await api.getPublishedContent(
        type: 'tip',
        placement: 'home',
      );
      expect(tips3.length, 1);
      expect(adapter.requestCount, 2);
    });

    test('reads published shared home layout and preserves valid empty layouts', () async {
      final adapter = _CountingAdapter()
        ..responseJson =
            '{"status":"success","data":{"schema_version":2,"revision":4,"sections":[{"id":"hero","type":"banner","items":[{"id":"banner-1","title":"Shared","metadata":{"bannerPlacement":"Home hero"}}]},{"id":"welcome","type":"dialog","items":[{"id":"welcome-1","title":"Welcome","actionUrl":"/hair-test","metadata":{"triggerType":"home_entry","frequencyCap":"daily","animation":{"preset":"fade_slide","durationMs":320,"delayMs":0}}}]}]}}';
      final api = ContentApi(dio: Dio()..httpClientAdapter = adapter);
      final items = await api.getPublishedHomeContent(platform: 'ios');
      expect(adapter.lastPlatform, 'ios');
      expect(adapter.lastSurface, 'mobile_home');
      expect(items?.map((item) => item.id), ['banner-1', 'welcome-1']);
      final overlay = items!.last;
      expect(overlay.type, 'dialog');
      expect(overlay.metadata['triggerType'], 'home_entry');
      expect(overlay.metadata['animation']['preset'], 'fade_slide');

      ContentApi.clearCache();
      adapter.responseJson = '{"status":"success","data":{"schema_version":1,"revision":5,"sections":[]}}';
      final emptyApi = ContentApi(dio: Dio()..httpClientAdapter = adapter);
      final empty = await emptyApi.getPublishedHomeContent(platform: 'android');
      expect(empty?.single.id, '__empty_home_layout__');
    });
  });
}
