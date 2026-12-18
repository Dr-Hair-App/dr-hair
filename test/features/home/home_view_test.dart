import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../helpers/product_test_fixtures.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:dr_hair/features/care/presentation/viewmodels/care_cubit.dart';
import 'package:dr_hair/features/app_config/data/app_config_repository.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_cubit.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_state.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/home/domain/models/home_action_card.dart';
import 'package:dr_hair/features/home/presentation/viewmodels/home_summary_cubit.dart';
import 'package:dr_hair/features/home/presentation/viewmodels/home_summary_state.dart';
import 'package:dr_hair/features/home/presentation/views/home_view.dart';
import 'package:dr_hair/features/home/data/content_api.dart';
import 'package:dr_hair/core/theme/app_theme.dart';
import 'package:dr_hair/core/widgets/custom_cached_image.dart';
import 'package:dr_hair/features/shop/data/models/category_model.dart';
import 'package:dr_hair/features/shop/data/models/product_model.dart';
import 'package:dr_hair/features/shop/domain/repositories/product_repository.dart';
import 'package:dr_hair/features/reviews/data/datasources/review_remote_data_source.dart';
import 'package:dr_hair/features/reviews/data/models/review_model.dart';
import 'package:dr_hair/features/videos/domain/models/video_story_model.dart';
import 'package:dr_hair/features/videos/domain/repositories/video_repository.dart';

import '../../helpers/video_test_fixtures.dart';

class _FakeReviewRemoteDataSource extends Fake
    implements ReviewRemoteDataSource {
  @override
  Future<List<ReviewModel>> getReviews({
    String? category,
    String? productId,
    int? page,
    bool forceRefresh = false,
  }) async {
    return const [
      ReviewModel(
        id: 'rev-1',
        name: 'Rahul Sharma',
        rating: 5,
        category: 'Hair Fall',
        comment: 'Great clinical progress in 3 months with verified treatment.',
      ),
    ];
  }

  @override
  Future<GoogleReviewsPayload> getGoogleReviews({
    bool forceRefresh = false,
  }) async {
    return const GoogleReviewsPayload(
      reviews: [
        ReviewModel(
          id: 'g-1',
          name: 'Kartik Sanel',
          rating: 5,
          treatment: 'Google Maps · Jaipur Clinic',
          category: 'Regrowth',
          comment: 'Fantastic results at Dr. Hair.',
          verified: true,
        ),
      ],
      averageRating: 4.8,
    );
  }
}

class _FakeHomeProductRepository implements ProductRepository {
  @override
  Future<({List<ProductItem> items, bool hasMore, int total})> getProducts({
    String? category,
    String? rootCause,
    String? query,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    final items = ProductTestFixtures.catalog.take(limit).toList();
    return (items: items, hasMore: false, total: items.length);
  }

  @override
  Future<ProductItem?> getProductById(
    String id, {
    bool forceRefresh = false,
  }) async {
    for (final product in ProductTestFixtures.catalog) {
      if (product.id == id) return product;
    }
    return null;
  }

  @override
  Future<List<CategoryItem>> getCategories({String? type}) async {
    return ProductTestFixtures.categories;
  }
}

class _PendingProductRepository implements ProductRepository {
  final Future<({List<ProductItem> items, bool hasMore, int total})>
  pendingFuture;

  _PendingProductRepository(this.pendingFuture);

  @override
  Future<({List<ProductItem> items, bool hasMore, int total})> getProducts({
    String? category,
    String? rootCause,
    String? query,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) => pendingFuture;

  @override
  Future<ProductItem?> getProductById(
    String id, {
    bool forceRefresh = false,
  }) async => null;

  @override
  Future<List<CategoryItem>> getCategories({String? type}) async => [];
}

class _FakeHomeVideoRepository implements VideoRepository {
  @override
  Future<({List<VideoStoryModel> items, bool hasMore, int total, int page})>
  getVideos({
    int page = 1,
    int limit = 10,
    String? category,
    String? placement = 'reels',
  }) async {
    final items = VideoTestFixtures.testStories.take(limit).toList();
    return (items: items, hasMore: false, total: items.length, page: 1);
  }

  @override
  Future<List<String>> getVideoCategories() async {
    return const ['All', 'Hair Fall', 'Regrowth', 'Dandruff', 'Doctor Advice'];
  }
}

class _EmptyHomeVideoRepository implements VideoRepository {
  @override
  Future<({List<VideoStoryModel> items, bool hasMore, int total, int page})>
  getVideos({
    int page = 1,
    int limit = 10,
    String? category,
    String? placement = 'reels',
  }) async {
    return (
      items: const <VideoStoryModel>[],
      hasMore: false,
      total: 0,
      page: 1,
    );
  }

  @override
  Future<List<String>> getVideoCategories() async => const [];
}

class _CountingProductRepository extends _FakeHomeProductRepository {
  int calls = 0;

  @override
  Future<({List<ProductItem> items, bool hasMore, int total})> getProducts({
    String? category,
    String? rootCause,
    String? query,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) {
    calls++;
    return super.getProducts(
      category: category,
      rootCause: rootCause,
      query: query,
      page: page,
      limit: limit,
    );
  }
}

class _CountingHomeVideoRepository extends _EmptyHomeVideoRepository {
  int calls = 0;

  @override
  Future<({List<VideoStoryModel> items, bool hasMore, int total, int page})>
  getVideos({
    int page = 1,
    int limit = 10,
    String? category,
    String? placement = 'reels',
  }) {
    calls++;
    return super.getVideos(
      page: page,
      limit: limit,
      category: category,
      placement: placement,
    );
  }
}

class _BannerContentAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'status': 'success',
        'data': [
          {
            'id': 'banner-product-1',
            'type': 'banner',
            'title': 'Care starts today',
            'subtitle': 'A focused hair care plan',
            'imageUrl': '',
            'actionUrl': '/products/prd-hero-01',
            'placement': 'home',
            'status': 'published',
            'metadata': {
              'bannerPlacement': 'Home hero',
              'category': 'Personal Care',
              'ctaText': 'Shop this product',
              'heightPercent': 34,
              'richTextTitle': true,
              'titleColor': '#19375e',
              'titleAccentText': 'today',
              'titleAccentColor': '#0b8980',
              'layers': {
                'image': {
                  'x': 38,
                  'y': 30,
                  'width': 78,
                  'height': 70,
                  'z': 0,
                  'visible': true,
                  'fit': 'contain',
                },
                'badge': {
                  'x': 6,
                  'y': 17,
                  'width': 49,
                  'height': 12,
                  'z': 2,
                  'visible': true,
                },
                'title': {
                  'x': 6,
                  'y': 33,
                  'width': 75,
                  'height': 24,
                  'z': 3,
                  'visible': true,
                },
                'subtitle': {
                  'x': 6,
                  'y': 59,
                  'width': 70,
                  'height': 14,
                  'z': 4,
                  'visible': true,
                },
                'cta': {
                  'x': 6,
                  'y': 76,
                  'width': 52,
                  'height': 17,
                  'z': 5,
                  'visible': true,
                },
              },
            },
          },
          {
            'id': 'expired-banner',
            'type': 'banner',
            'title': 'Expired campaign must stay hidden',
            'imageUrl': '',
            'actionUrl': '/shop',
            'placement': 'home',
            'status': 'published',
            'metadata': {
              'bannerPlacement': 'Home card',
              'endsAt': '2000-01-01',
            },
          },
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SharedHomeLayoutAdapter implements HttpClientAdapter {
  String? lastPlatform;
  String? lastSurface;
  int requestCount = 0;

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
      jsonEncode({
        'status': 'success',
        'data': {
          'schema_version': 1,
          'revision': 12,
          'platform': lastPlatform,
          'surface': lastSurface,
          'locale': 'en-IN',
          'sections': [
            {
              'id': 'home-banners',
              'type': 'banner',
              'order': 0,
              'items': [
                {
                  'id': 'shared-hero-1',
                  'title': 'Shared first banner',
                  'subtitle': 'Published from Admin',
                  'actionUrl': '/products/prd-hero-01',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home hero',
                    'ctaText': 'Open product',
                    'heightPercent': 34,
                  },
                },
                {
                  'id': 'shared-hero-2',
                  'title': 'Shared second banner',
                  'actionUrl': '/hair-test',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home hero',
                    'ctaText': 'Start assessment',
                    'heightPercent': 34,
                  },
                },
                {
                  'id': 'shared-home-card',
                  'title': 'Shared home card',
                  'actionUrl': '/products/prd-hero-01',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home card',
                    'ctaText': 'View care',
                    'heightPercent': 26,
                  },
                },
              ],
            },
          ],
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _PendingContentApi extends ContentApi {
  final Future<List<ContentItem>> pendingContent;
  bool forceRefreshReceived = false;

  _PendingContentApi(this.pendingContent) : super(dio: Dio());

  @override
  Future<List<ContentItem>?> getPublishedHomeContent({
    required String platform,
    String surface = 'mobile_home',
    String locale = 'en-IN',
    bool forceRefresh = false,
  }) async {
    return null;
  }

  @override
  Future<List<ContentItem>> getPublishedContent({
    String? type,
    List<String>? types,
    String? placement,
    int? limit,
    String? platform,
    bool forceRefresh = false,
  }) {
    forceRefreshReceived = forceRefresh;
    return pendingContent;
  }
}

class _CountingReviewDataSource extends _FakeReviewRemoteDataSource {
  int calls = 0;

  @override
  Future<List<ReviewModel>> getReviews({
    String? category,
    String? productId,
    int? page,
    bool forceRefresh = false,
  }) {
    calls++;
    return super.getReviews(
      category: category,
      productId: productId,
      page: page,
      forceRefresh: forceRefresh,
    );
  }
}

class _StaticFeatureRepository extends AppConfigRepository {
  final Map<String, bool> flags;

  _StaticFeatureRepository(this.flags);

  @override
  bool get hasFreshCache => true;

  @override
  Map<String, bool> getCachedFeatures() => flags;

  @override
  AppointmentBillingConfig getCachedBillingConfig() =>
      const AppointmentBillingConfig();
}

Future<void> _scrollHomeUntil(WidgetTester tester, Finder target) async {
  final homeScroll = find.byType(CustomScrollView).first;
  for (var attempt = 0; attempt < 12 && target.evaluate().isEmpty; attempt++) {
    await tester.drag(homeScroll, const Offset(0, -520));
    await tester.pumpAndSettle();
  }
}

void main() {
  test(
    'home content target resolves consistently for web, Android and iOS',
    () {
      expect(
        resolveHomeContentPlatform(
          isWeb: true,
          targetPlatform: TargetPlatform.iOS,
        ),
        'web',
      );
      expect(
        resolveHomeContentPlatform(
          isWeb: false,
          targetPlatform: TargetPlatform.android,
        ),
        'android',
      );
      expect(
        resolveHomeContentPlatform(
          isWeb: false,
          targetPlatform: TargetPlatform.iOS,
        ),
        'ios',
      );
    },
  );

  Widget buildHomeView({
    VoidCallback? onStartHairTest,
    ReviewRemoteDataSource? reviewDataSource,
    ContentApi? contentApi,
  }) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<CareCubit>(create: (_) => CareCubit()),
        BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: HomeView(
            onStartHairTest: onStartHairTest ?? () {},
            productRepository: _FakeHomeProductRepository(),
            videoRepository: _FakeHomeVideoRepository(),
            reviewDataSource: reviewDataSource ?? _FakeReviewRemoteDataSource(),
            contentApi: contentApi,
          ),
        ),
      ),
    );
  }

  testWidgets('Home skips network fetches for disabled optional sections', (
    tester,
  ) async {
    final configCubit = AppConfigCubit(
      repository: _StaticFeatureRepository(const {
        'shop': false,
        'reviews': false,
        'videos': false,
      }),
    );
    addTearDown(configCubit.close);
    final products = _CountingProductRepository();
    final videos = _CountingHomeVideoRepository();
    final reviews = _CountingReviewDataSource();

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AppConfigCubit>.value(value: configCubit),
          BlocProvider<CareCubit>(create: (_) => CareCubit()),
          BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: HomeView(
              onStartHairTest: () {},
              productRepository: products,
              videoRepository: videos,
              reviewDataSource: reviews,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(products.calls, 0);
    expect(videos.calls, 0);
    expect(reviews.calls, 0);
    expect(find.text('Essential Products'), findsNothing);
    expect(find.text('Voices of Success'), findsNothing);
    expect(find.text('Real Patient Stories'), findsNothing);
  });

  testWidgets(
    'HomeView shows a banner skeleton until the managed content API responds',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final pendingContent = Completer<List<ContentItem>>();
      final contentApi = _PendingContentApi(pendingContent.future);
      await tester.pumpWidget(buildHomeView(contentApi: contentApi));
      await tester.pump();

      expect(find.byKey(const ValueKey('home_banner_loading')), findsOneWidget);
      expect(contentApi.forceRefreshReceived, isTrue);
      expect(
        find.byWidgetPredicate((widget) => widget is Skeletonizer),
        findsWidgets,
      );
      expect(
        find.text('Your hair care journey starts right here'),
        findsNothing,
      );

      pendingContent.complete(const <ContentItem>[]);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home_banner_loading')), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text
                  .toPlainText()
                  .replaceAll(RegExp(r'\s+'), ' ')
                  .contains('Your hair care journey'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'managed home banner renders rich title and opens its product route',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        ContentApi.clearCache();
      });
      ContentApi.clearCache();
      final dio = Dio()..httpClientAdapter = _BannerContentAdapter();
      final contentApi = ContentApi(dio: dio);
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider<CareCubit>(create: (_) => CareCubit()),
                BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
              ],
              child: Scaffold(
                body: HomeView(
                  onStartHairTest: () {},
                  contentApi: contentApi,
                  productRepository: _FakeHomeProductRepository(),
                  videoRepository: _EmptyHomeVideoRepository(),
                  reviewDataSource: _FakeReviewRemoteDataSource(),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/products/:productId',
            builder: (context, state) => Scaffold(
              body: Text(
                'Product destination: ${state.pathParameters['productId']}',
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      );
      await tester.pumpAndSettle();

      expect(find.text('Care starts today'), findsOneWidget);
      expect(find.text('Expired campaign must stay hidden'), findsNothing);
      final title = tester.widget<Text>(find.text('Care starts today'));
      final titleSpan = title.textSpan! as TextSpan;
      final accent = titleSpan.children!.whereType<TextSpan>().singleWhere(
        (span) => span.text == 'today',
      );
      expect(accent.style?.color, const Color(0xff0b8980));
      expect(find.text('Personal Care'), findsOneWidget);
      expect(find.text('Shop this product'), findsOneWidget);
      await tester.tap(find.text('Shop this product'));
      await tester.pumpAndSettle();
      expect(find.text('Product destination: prd-hero-01'), findsOneWidget);
    },
  );

  for (final targetPlatform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'shared Admin layout renders all hero banners and home cards on ${targetPlatform.name}',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        debugDefaultTargetPlatformOverride = targetPlatform;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          debugDefaultTargetPlatformOverride = null;
          ContentApi.clearCache();
        });
        ContentApi.clearCache();

        final adapter = _SharedHomeLayoutAdapter();
        final contentApi = ContentApi(dio: Dio()..httpClientAdapter = adapter);
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => MultiBlocProvider(
                providers: [
                  BlocProvider<CareCubit>(create: (_) => CareCubit()),
                  BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
                ],
                child: Scaffold(
                  body: HomeView(
                    onStartHairTest: () {},
                    contentApi: contentApi,
                    productRepository: _FakeHomeProductRepository(),
                    videoRepository: _EmptyHomeVideoRepository(),
                    reviewDataSource: _FakeReviewRemoteDataSource(),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/products/:productId',
              builder: (context, state) => Scaffold(
                body: Text(
                  'Product destination: ${state.pathParameters['productId']}',
                ),
              ),
            ),
            GoRoute(
              path: '/hair-test',
              builder: (context, state) =>
                  const Scaffold(body: Text('Assessment destination')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
        );
        await tester.pumpAndSettle();

        expect(adapter.requestCount, 1);
        expect(
          adapter.lastPlatform,
          targetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        );
        expect(adapter.lastSurface, 'mobile_home');
        expect(find.text('Shared first banner'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('shared_home_hero_carousel')),
          findsOneWidget,
        );
        expect(find.text('1 / 2'), findsOneWidget);

        await tester.drag(
          find.byKey(const ValueKey('shared_home_hero_carousel')),
          const Offset(-320, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('Shared second banner'), findsOneWidget);
        expect(find.text('2 / 2'), findsOneWidget);

        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -520),
        );
        await tester.pumpAndSettle();
        expect(find.text('Shared home card'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'HomeView prioritizes products and care access before optional information',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildHomeView());
      await tester.pumpAndSettle();

      // Verify the home screen and its first patient action.
      expect(find.byType(HomeView), findsOneWidget);
      await _scrollHomeUntil(tester, find.text('Essential Products'));
      expect(find.text('Essential Products'), findsOneWidget);
      await _scrollHomeUntil(tester, find.text('URGENT CARE'));
      expect(find.text('Clinic Consultation'), findsOneWidget);
      expect(find.text('URGENT CARE'), findsOneWidget);
      await _scrollHomeUntil(tester, find.text('Voices of Success'));
      expect(find.text('Voices of Success'), findsOneWidget);
      expect(find.text('50M+'), findsNothing);
      expect(find.text('20,000+'), findsNothing);
      expect(find.text('18,000+'), findsNothing);
      expect(find.text('Trusted by Thousands'), findsNothing);
    },
  );

  testWidgets('HomeView scrolls to reveal Reviews and Video Stories below', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildHomeView());
    await tester.pumpAndSettle();

    await _scrollHomeUntil(tester, find.text('Voices of Success'));
    expect(find.text('Voices of Success'), findsOneWidget);

    await _scrollHomeUntil(tester, find.text('Real Patient Stories'));
    expect(find.text('Real Patient Stories'), findsOneWidget);
  });

  testWidgets(
    'HomeView displays Pending Assessment Stepper and triggers onStartHairTest',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      bool started = false;
      await tester.pumpWidget(
        buildHomeView(
          onStartHairTest: () {
            started = true;
          },
        ),
      );
      await tester.pumpAndSettle();

      // Verify Stepper Header and Milestone labels
      expect(find.text('Hair & Scalp Assessment'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('Pattern'), findsOneWidget);
      expect(find.text('Scalp'), findsOneWidget);
      expect(find.text('Habits'), findsOneWidget);
      expect(find.text('Photos'), findsOneWidget);

      // Verify Stepper CTA button and interaction
      final ctaButton = find.text('Start Free Hair Assessment');
      expect(ctaButton, findsOneWidget);

      await tester.ensureVisible(ctaButton);
      await tester.tap(ctaButton);
      await tester.pumpAndSettle();

      expect(started, isTrue);
    },
  );

  testWidgets(
    'HomeView renders Skeletonizer shimmer while products and videos are loading',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final completer =
          Completer<({List<ProductItem> items, bool hasMore, int total})>();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CareCubit>(create: (_) => CareCubit()),
            BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: HomeView(
                onStartHairTest: () {},
                productRepository: _PendingProductRepository(completer.future),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // The product section is lazily built below the initial viewport.
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -900),
      );
      await tester.pump();

      // Verify Skeletonizer shimmer cards are displayed during loading
      expect(
        find.byWidgetPredicate((widget) => widget is Skeletonizer),
        findsWidgets,
      );

      // Verify no CircularProgressIndicator is rendered
      expect(find.byType(CircularProgressIndicator), findsNothing);

      completer.complete((items: <ProductItem>[], hasMore: false, total: 0));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'HomeView hides Real Patient Stories section completely when stories list is empty',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CareCubit>(create: (_) => CareCubit()),
            BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: HomeView(
                onStartHairTest: () {},
                productRepository: _FakeHomeProductRepository(),
                videoRepository: _EmptyHomeVideoRepository(),
                reviewDataSource: _FakeReviewRemoteDataSource(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Real Patient Stories'), findsNothing);
      expect(find.text('Watch All'), findsNothing);
      expect(find.text('No video stories are published yet.'), findsNothing);
    },
  );

  testWidgets(
    'HomeView renders new clinical report card with title, view all, and unread highlight when report exists',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final summaryCubit = HomeSummaryCubit();
      summaryCubit.emit(
        const HomeSummaryState(
          data: HomeSummaryData(
            latestReport: {
              'id': 'rep_new_1',
              'title': 'Trichoscopy Scalp Examination',
              'file_name': 'trichoscopy_report.pdf',
              'bytes': 1572864,
              'uploaded_by': 'Dr. Jai Bansal',
              'created_at': '2026-11-19T10:00:00Z',
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CareCubit>(create: (_) => CareCubit()),
            BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: HomeView(
                onStartHairTest: () {},
                homeSummaryCubit: summaryCubit,
                productRepository: _FakeHomeProductRepository(),
                videoRepository: _FakeHomeVideoRepository(),
                reviewDataSource: _FakeReviewRemoteDataSource(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Clinical Reports'), findsOneWidget);
      expect(find.text('View all'), findsOneWidget);
      expect(find.text('Trichoscopy Scalp Examination'), findsOneWidget);
      expect(find.text('NEW'), findsOneWidget);
      expect(find.textContaining('Received: 19 Nov 2026'), findsOneWidget);
    },
  );

  testWidgets(
    'SDUI Home hero falls back to hair_bennar.png, filters non-banner items, and renders linear gradient',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        ContentApi.clearCache();
      });
      ContentApi.clearCache();

      final adapter = _StaticJsonContentAdapter({
        'status': 'success',
        'data': {
          'schema_version': 1,
          'revision': 20,
          'platform': 'android',
          'surface': 'mobile_home',
          'locale': 'en-IN',
          'sections': [
            {
              'id': 'home-banners',
              'type': 'banner',
              'order': 0,
              'items': [
                {
                  'id': 'mixed-faq-1',
                  'type': 'faq',
                  'title': 'Mixed FAQ must not render as hero',
                  'status': 'published',
                  'metadata': {'bannerPlacement': 'Home hero'},
                },
                {
                  'id': 'sdui-hero-fallback',
                  'type': 'banner',
                  'title': 'Doctor led recovery',
                  'subtitle': 'Tailored plan for your scalp',
                  'imageUrl': '',
                  'actionUrl': '/hair-test',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home hero',
                    'badge': 'Doctor Led',
                    'ctaText': 'Start Assessment',
                    'heightPercent': 34,
                    'backgroundType': 'linear',
                    'backgroundColor': '#fef3c7',
                    'backgroundColorEnd': '#fde68a',
                    'gradientAngle': 90,
                  },
                },
              ],
            },
          ],
        },
      });
      final contentApi = ContentApi(dio: Dio()..httpClientAdapter = adapter);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MultiBlocProvider(
            providers: [
              BlocProvider<CareCubit>(create: (_) => CareCubit()),
              BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
            ],
            child: Scaffold(
              body: HomeView(
                onStartHairTest: () {},
                contentApi: contentApi,
                productRepository: _FakeHomeProductRepository(),
                videoRepository: _EmptyHomeVideoRepository(),
                reviewDataSource: _FakeReviewRemoteDataSource(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mixed FAQ must not render as hero'), findsNothing);
      expect(find.text('Doctor Led'), findsOneWidget);
      expect(find.text('Doctor led recovery'), findsOneWidget);
      expect(find.text('Start Assessment'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_card_scrim')), findsNothing);

      final heroAssetImage = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/hair_bennar.png',
      );
      expect(heroAssetImage, findsOneWidget);

      final gradientBox = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) {
            final dec = box.decoration;
            return dec is BoxDecoration &&
                dec.gradient is LinearGradient &&
                (dec.gradient as LinearGradient).colors.length == 2 &&
                (dec.gradient as LinearGradient).colors.first ==
                    const Color(0xFFFEF3C7) &&
                (dec.gradient as LinearGradient).colors.last ==
                    const Color(0xFFFDE68A);
          });
      expect(gradientBox, isNotEmpty);
    },
  );

  testWidgets(
    'SDUI Home card places dark scrim above image (z=1) and below text layers, and aligns center/right content with compact CTA pill',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        ContentApi.clearCache();
      });
      ContentApi.clearCache();

      final adapter = _StaticJsonContentAdapter({
        'status': 'success',
        'data': {
          'schema_version': 1,
          'revision': 21,
          'platform': 'android',
          'surface': 'mobile_home',
          'locale': 'en-IN',
          'sections': [
            {
              'id': 'home-banners',
              'type': 'banner',
              'order': 0,
              'items': [
                {
                  'id': 'sdui-hero-center',
                  'type': 'banner',
                  'title': 'Centered hero headline',
                  'subtitle': 'Centered hero subtitle',
                  'imageUrl': '',
                  'actionUrl': '/hair-test',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home hero',
                    'badge': 'Center Badge',
                    'ctaText': 'Center CTA',
                    'contentAlignment': 'center',
                    'heightPercent': 34,
                    'typography': {
                      'title': {
                        'size': 28,
                        'weight': 800,
                        'italic': true,
                        'family': 'serif',
                      },
                      'subtitle': {'size': 16, 'align': 'center'},
                    },
                    'layers': {
                      'image': {
                        'x': 38,
                        'y': 30,
                        'width': 78,
                        'height': 70,
                        'z': 0,
                        'visible': false,
                        'fit': 'contain',
                      },
                      'badge': {
                        'x': 6,
                        'y': 14,
                        'width': 88,
                        'height': 12,
                        'z': 2,
                        'visible': true,
                      },
                      'title': {
                        'x': 6,
                        'y': 30,
                        'width': 88,
                        'height': 22,
                        'z': 3,
                        'visible': true,
                      },
                      'subtitle': {
                        'x': 6,
                        'y': 54,
                        'width': 88,
                        'height': 14,
                        'z': 4,
                        'visible': true,
                      },
                      'cta': {
                        'x': 6,
                        'y': 72,
                        'width': 88,
                        'height': 16,
                        'z': 5,
                        'visible': true,
                      },
                    },
                  },
                },
                {
                  'id': 'sdui-card-right',
                  'type': 'banner',
                  'title': 'Right aligned card',
                  'subtitle': 'Right aligned copy',
                  'imageUrl': '/images/card.jpg',
                  'actionUrl': '/products',
                  'status': 'published',
                  'metadata': {
                    'bannerPlacement': 'Home card',
                    'badge': 'Card Badge',
                    'ctaText': 'Explore',
                    'contentAlignment': 'right',
                    'heightPercent': 26,
                  },
                },
              ],
            },
          ],
        },
      });
      final contentApi = ContentApi(dio: Dio()..httpClientAdapter = adapter);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MultiBlocProvider(
            providers: [
              BlocProvider<CareCubit>(create: (_) => CareCubit()),
              BlocProvider<HairTestCubit>(create: (_) => HairTestCubit()),
            ],
            child: Scaffold(
              body: HomeView(
                onStartHairTest: () {},
                contentApi: contentApi,
                productRepository: _FakeHomeProductRepository(),
                videoRepository: _EmptyHomeVideoRepository(),
                reviewDataSource: _FakeReviewRemoteDataSource(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify center alignment on hero layers + compact CTA pill.
      final heroBadgeAlign = tester.widget<Align>(
        find
            .ancestor(
              of: find.text('Center Badge'),
              matching: find.byType(Align),
            )
            .first,
      );
      expect(heroBadgeAlign.alignment, Alignment.center);

      final heroTitleAlign = tester.widget<Align>(
        find
            .ancestor(
              of: find.text('Centered hero headline'),
              matching: find.byType(Align),
            )
            .first,
      );
      expect(heroTitleAlign.alignment, Alignment.topCenter);
      expect(
        tester.widget<Text>(find.text('Centered hero headline')).textAlign,
        TextAlign.center,
      );
      final titleStyle =
          (tester.widget<Text>(find.text('Centered hero headline')).textSpan
                  as TextSpan)
              .style!;
      expect(titleStyle.fontSize, 28);
      expect(titleStyle.fontWeight, FontWeight.w800);
      expect(titleStyle.fontStyle, FontStyle.italic);
      expect(titleStyle.fontFamily, 'serif');

      final heroSubtitleAlign = tester.widget<Align>(
        find
            .ancestor(
              of: find.text('Centered hero subtitle'),
              matching: find.byType(Align),
            )
            .first,
      );
      expect(heroSubtitleAlign.alignment, Alignment.topCenter);
      expect(
        tester.widget<Text>(find.text('Centered hero subtitle')).textAlign,
        TextAlign.center,
      );
      expect(
        tester
            .widget<Text>(find.text('Centered hero subtitle'))
            .style
            ?.fontSize,
        16,
      );

      final heroCtaAlignFinder = find
          .ancestor(of: find.text('Center CTA'), matching: find.byType(Align))
          .first;
      expect(
        tester.widget<Align>(heroCtaAlignFinder).alignment,
        Alignment.center,
      );
      final heroCtaPillFinder = find
          .ancestor(
            of: find.text('Center CTA'),
            matching: find.byType(Container),
          )
          .first;
      expect(
        tester.getSize(heroCtaPillFinder).width,
        lessThan(tester.getSize(heroCtaAlignFinder).width),
      );

      // Verify Home card scrim z-order and right alignment.
      final scrimFinder = find.byKey(const ValueKey('home_card_scrim'));
      expect(scrimFinder, findsOneWidget);
      final cardStack = tester.widget<Stack>(
        find.ancestor(of: scrimFinder, matching: find.byType(Stack)).first,
      );
      expect(cardStack.children.length, 6);
      final imagePositioned = cardStack.children[0] as Positioned;
      expect(imagePositioned.child, isA<CustomCachedImage>());
      expect(cardStack.children[1].key, const ValueKey('home_card_scrim'));

      final cardBadgeAlign = tester.widget<Align>(
        find
            .ancestor(of: find.text('Card Badge'), matching: find.byType(Align))
            .first,
      );
      expect(cardBadgeAlign.alignment, Alignment.centerRight);

      final cardTitleAlign = tester.widget<Align>(
        find
            .ancestor(
              of: find.text('Right aligned card'),
              matching: find.byType(Align),
            )
            .first,
      );
      expect(cardTitleAlign.alignment, Alignment.topRight);
      expect(
        tester.widget<Text>(find.text('Right aligned card')).textAlign,
        TextAlign.right,
      );

      final cardSubtitleAlign = tester.widget<Align>(
        find
            .ancestor(
              of: find.text('Right aligned copy'),
              matching: find.byType(Align),
            )
            .first,
      );
      expect(cardSubtitleAlign.alignment, Alignment.topRight);
      expect(
        tester.widget<Text>(find.text('Right aligned copy')).textAlign,
        TextAlign.right,
      );

      final cardCtaAlignFinder = find
          .ancestor(of: find.text('Explore'), matching: find.byType(Align))
          .first;
      expect(
        tester.widget<Align>(cardCtaAlignFinder).alignment,
        Alignment.centerRight,
      );
      final cardCtaPillFinder = find
          .ancestor(of: find.text('Explore'), matching: find.byType(Container))
          .first;
      expect(
        tester.getSize(cardCtaPillFinder).width,
        lessThan(tester.getSize(cardCtaAlignFinder).width),
      );
    },
  );
}

class _StaticJsonContentAdapter implements HttpClientAdapter {
  final Map<String, dynamic> payload;

  _StaticJsonContentAdapter(this.payload);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
