import 'package:dio/dio.dart';
import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/features/shop/presentation/viewmodels/product_details_cubit.dart';
import 'package:dr_hair/features/shop/presentation/viewmodels/product_details_state.dart';
import 'package:dr_hair/features/shop/presentation/views/product_details_view.dart';
import 'package:dr_hair/features/shop/domain/repositories/product_repository.dart';
import 'package:dr_hair/features/shop/data/models/category_model.dart';
import 'package:dr_hair/features/shop/data/datasources/commerce_remote_data_source.dart';
import 'package:dr_hair/features/shop/data/services/pincode_delivery_service.dart';
import 'package:dr_hair/features/shop/presentation/viewmodels/cart_cubit.dart';
import 'package:dr_hair/features/reviews/data/datasources/review_remote_data_source.dart';
import 'package:dr_hair/features/reviews/data/models/review_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/product_test_fixtures.dart';

class _ProductDetailsRepository implements ProductRepository {
  final ProductItem? product;
  final Object? failure;
  final List<ProductItem> products;
  bool? lastForceRefresh;
  bool? lastProductsForceRefresh;
  String? lastCategory;
  int requests = 0;

  _ProductDetailsRepository({
    this.product,
    this.failure,
    this.products = const [],
  });

  @override
  Future<({List<ProductItem> items, bool hasMore, int total})> getProducts({
    String? category,
    String? rootCause,
    String? query,
    int page = 1,
    int limit = 16,
    bool forceRefresh = false,
  }) async {
    lastCategory = category;
    lastProductsForceRefresh = forceRefresh;
    return (items: products, hasMore: false, total: products.length);
  }

  @override
  Future<ProductItem?> getProductById(
    String id, {
    bool forceRefresh = false,
  }) async {
    requests++;
    lastForceRefresh = forceRefresh;
    if (failure != null) throw failure!;
    return product;
  }

  @override
  Future<List<CategoryItem>> getCategories({String? type}) async => const [];
}

class _FakeProductReviewRemoteDataSource extends ReviewRemoteDataSource {
  final List<ReviewModel> reviews;
  String? requestedProductId;
  String? requestedCategory;

  _FakeProductReviewRemoteDataSource(this.reviews) : super(dio: Dio());

  @override
  Future<List<ReviewModel>> getReviews({
    String? category,
    String? productId,
    int? page,
    bool forceRefresh = false,
  }) async {
    requestedCategory = category;
    requestedProductId = productId;
    return reviews;
  }
}

class _FakeSharePlatform extends SharePlatform {
  ShareParams? lastParams;

  @override
  Future<ShareResult> share(ShareParams params) async {
    lastParams = params;
    return const ShareResult('shared', ShareResultStatus.success);
  }
}

class _FakeCommerceRemoteDataSource extends CommerceRemoteDataSource {
  final bool shouldFail;
  int quoteCalls = 0;

  _FakeCommerceRemoteDataSource({this.shouldFail = false}) : super(dio: Dio());

  @override
  Future<Map<String, dynamic>> getShippingQuote({
    String? token,
    String? addressId,
    required String deliveryPincode,
    required List<Map<String, dynamic>> items,
    required String paymentGateway,
  }) async {
    quoteCalls++;
    if (shouldFail) {
      final requestOptions = RequestOptions(path: '/shipping/quote');
      throw DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 503,
          data: {
            'error': {
              'code': 'SHIPROCKET_NOT_CONFIGURED',
              'message': 'internal configuration detail',
            },
          },
        ),
      );
    }
    return {
      'courier': 'Test Courier',
      'shipping_fee': 79,
      'destination_pincode': deliveryPincode,
      'estimated_delivery': '3 days',
    };
  }
}

class _CartAwareMaterialApp extends StatelessWidget {
  final Widget home;

  const _CartAwareMaterialApp({required this.home});

  @override
  Widget build(BuildContext context) => BlocProvider<CartCubit>(
    create: (_) => CartCubit(syncWithBackend: false),
    child: MaterialApp(home: home),
  );
}

void main() {
  group('ProductSupplyPlan backend plans', () {
    test('adds quantity backed 2 and 3 month choices to a one month plan', () {
      final adminPlans = [
        const ProductSupplyPlan(
          title: '1 Month',
          subtitle: 'Starter bottle',
          price: 1000,
          mrp: 1500,
        ),
      ];

      final plans = ProductSupplyPlan.ensureThreePlans(adminPlans);
      expect(plans.length, 3);
      expect(plans[0].title, '1 Month');
      expect(plans[0].price, 1000);
      expect(plans[0].mrp, 1500);
      expect(plans[1].selectionTitle, '2 Months');
      expect(plans[1].title, '1 Month');
      expect(plans[1].packageQuantity, 2);
      expect(plans[1].packagePrice, 2000);
      expect(plans[1].packageMrp, 3000);
      expect(plans[2].selectionTitle, '3 Months');
      expect(plans[2].packageQuantity, 3);
      expect(plans[2].packagePrice, 3000);
      expect(plans[2].monthlyPrice, 1000);
    });

    test('when admin provides 3 plans, preserves all admin plans', () {
      final adminPlans = [
        const ProductSupplyPlan(
          title: 'Trial Pack',
          subtitle: '15 Days',
          price: 499,
          mrp: 699,
        ),
        const ProductSupplyPlan(
          title: 'Full Course',
          subtitle: '60 Days',
          price: 1699,
          mrp: 2499,
          badge: 'Popular',
        ),
        const ProductSupplyPlan(
          title: 'Annual Protocol',
          subtitle: '365 Days',
          price: 7999,
          mrp: 12999,
          badge: 'Elite',
        ),
      ];

      final plans = ProductSupplyPlan.ensureThreePlans(adminPlans);
      expect(plans.length, 3);
      expect(plans[0].title, 'Trial Pack');
      expect(plans[1].title, 'Full Course');
      expect(plans[2].title, 'Annual Protocol');
    });

    test(
      'when no plan is configured, product remains unavailable for purchase',
      () {
        final plans = ProductSupplyPlan.ensureThreePlans([]);
        expect(plans, isEmpty);
      },
    );
  });
  group('ProductDetailsCubit', () {
    late ProductDetailsCubit cubit;

    setUp(() {
      cubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
      );
    });

    tearDown(() {
      cubit.close();
    });

    test('initial state uses the supplied product and its plans', () {
      expect(cubit.state.quantity, 1);
      expect(cubit.state.selectedSupplyIndex, 1);
      expect(cubit.state.currentUnitPrice, 2339);
      expect(cubit.state.totalPrice, 2339);
      expect(cubit.state.isFavorite, false);
      expect(cubit.state.activeTab, 0);
      expect(cubit.state.product.name, 'Follicle Booster Serum');
    });

    test(
      'loads only in stock recommendations from the exact category',
      () async {
        final sameCategory = ProductItem.fromJson({
          ...ProductTestFixtures.follicleSerum.toJson(),
          'id': 'another-hair-product',
          'name': 'Another Hair Product',
        });
        final repository = _ProductDetailsRepository(
          products: [sameCategory, ProductTestFixtures.biotinComplex],
        );
        final detailCubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
          repository: repository,
        );

        await detailCubit.loadRecommendations(forceRefresh: true);

        expect(repository.lastCategory, 'Hair');
        expect(repository.lastProductsForceRefresh, true);
        expect(detailCubit.state.recommendedProducts, [sameCategory]);
        await detailCubit.close();
      },
    );

    test(
      'loads reviews lazily for the product and rejects other product IDs',
      () async {
        const currentReview = ReviewModel(
          id: 'current-review',
          productId: 'test-follicle-serum',
          name: 'Product patient',
          rating: 5,
          category: 'Product',
          comment: 'Useful review',
          verified: true,
        );
        const unrelatedReview = ReviewModel(
          id: 'unrelated-review',
          productId: 'another-product',
          name: 'Different product patient',
          rating: 4,
          category: 'Product',
          comment: 'Not for this product',
          verified: true,
        );
        final reviews = _FakeProductReviewRemoteDataSource([
          currentReview,
          unrelatedReview,
        ]);
        final detailCubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
          reviewDataSource: reviews,
        );

        detailCubit.selectTab(4);
        await Future<void>.delayed(Duration.zero);

        expect(reviews.requestedCategory, 'product');
        expect(reviews.requestedProductId, 'test-follicle-serum');
        expect(detailCubit.state.productReviews, [currentReview]);
        await detailCubit.close();
      },
    );

    test(
      'route hydration fetches full product details despite a list item',
      () async {
        final detailedProduct = ProductItem(
          id: ProductTestFixtures.follicleSerum.id,
          name: ProductTestFixtures.follicleSerum.name,
          subtitle: 'Fresh detail response',
          category: ProductTestFixtures.follicleSerum.category,
          rating: 4.8,
          reviewsCount: 12,
          inStock: true,
          images: const [],
          supplyPlans: const [],
          benefits: const [],
          ingredients: const [],
          usageSteps: const [],
          clinicalMetrics: const [],
        );
        final repository = _ProductDetailsRepository(product: detailedProduct);
        final detailCubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
          repository: repository,
          fetchProductDetails: true,
        );
        await Future<void>.delayed(Duration.zero);

        expect(repository.requests, 1);
        expect(repository.lastForceRefresh, true);
        expect(detailCubit.state.product.subtitle, 'Fresh detail response');
        await detailCubit.close();
      },
    );

    test(
      'missing detail is not found while transport failure is retryable',
      () async {
        final notFoundCubit = ProductDetailsCubit(
          productId: 'missing-product',
          repository: _ProductDetailsRepository(),
        );
        await Future<void>.delayed(Duration.zero);
        expect(notFoundCubit.state.isNotFound, true);
        expect(notFoundCubit.state.hasLoadError, false);
        await notFoundCubit.close();

        final repository = _ProductDetailsRepository(
          failure: StateError('offline'),
        );
        final offlineCubit = ProductDetailsCubit(
          productId: 'offline-product',
          repository: repository,
        );
        await Future<void>.delayed(Duration.zero);
        expect(offlineCubit.state.isNotFound, false);
        expect(offlineCubit.state.hasLoadError, true);

        await offlineCubit.retryLoad();
        expect(repository.requests, 2);
        expect(repository.lastForceRefresh, true);
        await offlineCubit.close();
      },
    );

    test('selectSupplyPlan updates selected plan and prices', () {
      cubit.selectSupplyPlan(0); // 1 Month plan
      expect(cubit.state.selectedSupplyIndex, 0);
      expect(cubit.state.currentUnitPrice, 1299);
      expect(cubit.state.totalPrice, 1299);

      cubit.selectSupplyPlan(2); // 3 Month plan
      expect(cubit.state.selectedSupplyIndex, 2);
      expect(cubit.state.currentUnitPrice, 3195);
      expect(cubit.state.totalPrice, 3195);
    });

    test('quantity increment and decrement updates total price properly', () {
      cubit.selectSupplyPlan(0); // unit price = 1299
      expect(cubit.state.quantity, 1);
      expect(cubit.state.totalPrice, 1299);

      cubit.incrementQuantity();
      expect(cubit.state.quantity, 2);
      expect(cubit.state.totalPrice, 2598);

      cubit.decrementQuantity();
      expect(cubit.state.quantity, 1);
      expect(cubit.state.totalPrice, 1299);

      // Decrement below 1 should be a no-op
      cubit.decrementQuantity();
      expect(cubit.state.quantity, 1);
    });

    test('removeFromCart resets isAddedToCart and resets quantity to 1', () {
      cubit.addToCart();
      cubit.incrementQuantity();
      expect(cubit.state.isAddedToCart, true);
      expect(cubit.state.quantity, 2);

      cubit.removeFromCart();
      expect(cubit.state.isAddedToCart, false);
      expect(cubit.state.quantity, 1);
    });

    test('toggleFavorite toggles favorite state', () {
      expect(cubit.state.isFavorite, false);
      cubit.toggleFavorite();
      expect(cubit.state.isFavorite, true);
      cubit.toggleFavorite();
      expect(cubit.state.isFavorite, false);
    });

    test('selectTab, selectImage, and setFullscreen update state', () {
      cubit.selectTab(2);
      expect(cubit.state.activeTab, 2);

      cubit.selectImage(1);
      expect(cubit.state.activeImageIndex, 1);

      cubit.setFullscreen(true);
      expect(cubit.state.isFullscreenOpen, true);
      cubit.setFullscreen(false);
      expect(cubit.state.isFullscreenOpen, false);
    });
  });

  group('ProductDetailsView Widget Tests', () {
    testWidgets(
      'renders product details and interacts with supply plans and quantity',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const _CartAwareMaterialApp(
            home: ProductDetailsView(
              initialProduct: ProductTestFixtures.follicleSerum,
            ),
          ),
        );

        // Verify product titles and tags
        expect(find.text('Follicle Booster Serum'), findsOneWidget);
        expect(find.text('Choose a supply plan'), findsOneWidget);

        // Verify supply plans
        expect(find.text('1 Month'), findsOneWidget);
        expect(find.text('2 Months'), findsOneWidget);
        expect(find.text('3 Months'), findsOneWidget);

        // Verify initial Add button (defaults to index 1: 2 Months at 2339)
        expect(find.textContaining('Add to cart · ₹2339'), findsOneWidget);

        // Switch to 1 Month plan (price = 1299)
        await tester.ensureVisible(find.text('1 Month'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('1 Month'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Add to cart · ₹1299'), findsOneWidget);

        // Add to cart to show quantity controls
        await tester.tap(find.textContaining('Add to cart'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('product-added-controls')),
          findsOneWidget,
        );

        // Remove item from cart by tapping delete button (trash icon)
        await tester.tap(find.byIcon(LucideIcons.trash2));
        await tester.pumpAndSettle();
        expect(find.textContaining('Add to cart'), findsOneWidget);

        // Verify tabs
        await tester.ensureVisible(find.text('Benefits'));
        expect(find.text('Benefits'), findsOneWidget);
        expect(find.text('Ingredients'), findsOneWidget);
        expect(find.text('How to Use'), findsOneWidget);
        expect(find.text('Sample Results'), findsOneWidget);
      },
    );

    testWidgets('image swiping and thumbnail index synchronization', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
      );
      await tester.pumpWidget(
        _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
      );

      expect(cubit.state.activeImageIndex, 0);

      // Tap second thumbnail
      final secondThumbnail = find.bySemanticsLabel('Select image 2');
      expect(secondThumbnail, findsOneWidget);
      await tester.tap(secondThumbnail);
      await tester.pumpAndSettle();

      expect(cubit.state.activeImageIndex, 1);

      // Tap third thumbnail
      final thirdThumbnail = find.bySemanticsLabel('Select image 3');
      expect(thirdThumbnail, findsOneWidget);
      await tester.tap(thirdThumbnail);
      await tester.pumpAndSettle();

      expect(cubit.state.activeImageIndex, 2);
    });

    testWidgets('fullscreen viewer open and close interaction', (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
      );
      await tester.pumpWidget(
        _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
      );

      // Open fullscreen viewer via maximize button
      final fullscreenBtn = find.byIcon(LucideIcons.maximize2);
      expect(fullscreenBtn, findsOneWidget);
      await tester.tap(fullscreenBtn);
      await tester.pumpAndSettle();

      // Verify fullscreen viewer is open
      expect(find.text('1 of 3'), findsOneWidget);
      final closeBtn = find.bySemanticsLabel('Close fullscreen view');
      expect(closeBtn, findsOneWidget);

      // Close fullscreen viewer
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();

      // Returned to main view
      expect(find.text('1 of 3'), findsNothing);
      expect(find.text('Follicle Booster Serum'), findsOneWidget);
    });

    testWidgets('favorite toggle updates icon and semantic state', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
      );
      await tester.pumpWidget(
        _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
      );

      expect(cubit.state.isFavorite, false);
      expect(find.bySemanticsLabel('Add to wishlist'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Add to wishlist'));
      await tester.pumpAndSettle();

      expect(cubit.state.isFavorite, true);
      expect(find.bySemanticsLabel('Remove from wishlist'), findsOneWidget);
    });

    testWidgets('suggested products render and show accurate info', (
      tester,
    ) async {
      ProductItem.clearCachedProducts();
      ProductItem.cacheProducts([
        ...ProductTestFixtures.catalog,
        ProductItem(
          id: 'test-hair-category-shampoo',
          name: 'Hair Care Shampoo',
          subtitle: 'Gentle daily cleanser',
          category: 'Hair',
          rootCause: 'hair',
          rating: 4.5,
          reviewsCount: 3,
          inStock: true,
          images: const [],
          supplyPlans: const [
            ProductSupplyPlan(
              title: '1 Month',
              subtitle: 'One bottle',
              price: 500,
              mrp: 700,
            ),
          ],
          benefits: const [],
          ingredients: const [],
          usageSteps: const [],
          clinicalMetrics: const [],
        ),
      ]);
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const _CartAwareMaterialApp(
          home: ProductDetailsView(
            initialProduct: ProductTestFixtures.follicleSerum,
          ),
        ),
      );

      // Scroll down to suggested products
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      expect(find.text('Recommended for you'), findsOneWidget);
      expect(find.text('More in Hair'), findsOneWidget);
      expect(find.text('Hair Care Shampoo'), findsOneWidget);
      expect(find.text('Biotin Growth Complex'), findsNothing);
    });

    testWidgets('product reviews tab renders scoped API reviews accurately', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final reviews = _FakeProductReviewRemoteDataSource([
        const ReviewModel(
          id: 'review-1',
          productId: 'test-follicle-serum',
          name: 'Product patient',
          rating: 5,
          category: 'Product',
          comment: 'The product was easy to use.',
          verified: false,
        ),
      ]);
      final detailCubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
        reviewDataSource: reviews,
      );
      addTearDown(detailCubit.close);

      await tester.pumpWidget(
        _CartAwareMaterialApp(home: ProductDetailsView(cubit: detailCubit)),
      );
      await tester.tap(find.text('(12 reviews)'));
      await tester.pumpAndSettle();
      for (var attempt = 0; attempt < 5; attempt++) {
        if (find.text('Reviews').evaluate().isNotEmpty) break;
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -650),
        );
        await tester.pumpAndSettle();
      }
      expect(find.text('Reviews'), findsOneWidget);
      await tester.ensureVisible(find.text('Reviews'));
      await tester.tap(find.text('Reviews'));
      await tester.pumpAndSettle();
      expect(detailCubit.state.activeTab, 4);
      expect(detailCubit.state.productReviews, hasLength(1));
      expect(
        find.byKey(const ValueKey('product-reviews-loaded')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('product-reviews-loaded')),
      );
      await tester.pumpAndSettle();

      expect(reviews.requestedProductId, 'test-follicle-serum');
      expect(find.text('Product patient'), findsOneWidget);
      expect(find.text('The product was easy to use.'), findsOneWidget);
      expect(find.text('Verified'), findsNothing);
    });

    testWidgets(
      'purchase area remains readable and does not overflow on compact 320x568 screen',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const _CartAwareMaterialApp(
            home: ProductDetailsView(
              initialProduct: ProductTestFixtures.follicleSerum,
            ),
          ),
        );

        // Purchase button should be visible without any overflow
        expect(find.textContaining('Add to cart'), findsOneWidget);

        // Tap Add to cart to show quantity controls and View button
        await tester.tap(find.textContaining('Add to cart'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('product-added-controls')),
          findsOneWidget,
        );
        expect(find.byIcon(LucideIcons.shoppingBag), findsWidgets);
        expect(find.byIcon(LucideIcons.trash2), findsOneWidget);
      },
    );

    testWidgets(
      'ProductDetailsView renders custom initialProduct cleanly without hardcoding',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final customProduct =
            ProductTestFixtures.biotinComplex; // Biotin Growth Complex
        await tester.pumpWidget(
          _CartAwareMaterialApp(
            home: ProductDetailsView(initialProduct: customProduct),
          ),
        );

        expect(find.text('Biotin Growth Complex'), findsOneWidget);
        expect(
          find.text('DHT Blocker & Keratin Fortification Oral Supplements'),
          findsOneWidget,
        );
        expect(find.textContaining('Add to cart'), findsOneWidget);
        expect(find.text('₹1798'), findsWidgets);
      },
    );

    testWidgets(
      'ProductDetailsView displays unavailable page when product is not found',
      (tester) async {
        final cubit = ProductDetailsCubit(
          initialState: ProductDetailsState.initial(isNotFound: true),
        );
        await tester.pumpWidget(
          _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Product unavailable'), findsOneWidget);
        expect(
          find.text('This product is no longer available.'),
          findsOneWidget,
        );
        expect(find.text('Browse products'), findsOneWidget);
      },
    );

    testWidgets(
      'Product with one monthly plan offers quantity backed month options',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final singlePlanProduct = ProductItem(
          id: 'single-plan-product',
          name: 'Derma Spray',
          subtitle: 'Pure Minoxidil Formula',
          category: 'Treatment',
          rootCause: 'Hair',
          rating: 4.9,
          reviewsCount: 120,
          inStock: true,
          images: const [],
          supplyPlans: const [
            ProductSupplyPlan(
              title: '1 Month',
              subtitle: '60ml Solution',
              price: 1000,
              mrp: 1400,
            ),
          ],
          benefits: const [],
          ingredients: const [],
          usageSteps: const [],
          clinicalMetrics: const [],
        );

        final cartCubit = CartCubit(
          cache: AppLocalCache.inMemory(),
          syncWithBackend: false,
        );
        addTearDown(cartCubit.close);
        await tester.pumpWidget(
          BlocProvider<CartCubit>.value(
            value: cartCubit,
            child: MaterialApp(
              home: ProductDetailsView(initialProduct: singlePlanProduct),
            ),
          ),
        );

        expect(find.text('1 Month'), findsOneWidget);
        expect(find.text('2 Months'), findsOneWidget);
        expect(find.text('3 Months'), findsOneWidget);
        expect(find.textContaining('Add to cart · ₹1000'), findsOneWidget);
        await tester.tap(find.text('3 Months'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Add to cart · ₹3000'), findsOneWidget);
        await tester.tap(find.textContaining('Add to cart'));
        await tester.pumpAndSettle();
        expect(cartCubit.state.items, hasLength(1));
        expect(cartCubit.state.items.single['plan'], '1 Month');
        expect(cartCubit.state.items.single['price'], 1000);
        expect(cartCubit.state.items.single['quantity'], 3);
      },
    );

    testWidgets(
      'Skeletonizer applies soft light shimmer theme during loading state',
      (tester) async {
        final cubit = ProductDetailsCubit(
          initialState: ProductDetailsState.initial(isLoading: true),
        );
        await tester.pumpWidget(
          _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
        );

        final skeletonizer = tester.widget<Skeletonizer>(
          find.byWidgetPredicate((w) => w is Skeletonizer),
        );
        expect(skeletonizer.enabled, true);
        expect(skeletonizer.containersColor, Colors.white);
        expect(skeletonizer.effect, isA<ShimmerEffect>());
        final shimmer = skeletonizer.effect as ShimmerEffect;
        expect(shimmer.colors, contains(const Color(0xFFF1F5F9)));
        expect(shimmer.colors, contains(const Color(0xFFFFFFFF)));
      },
    );

    testWidgets(
      'Interactive tabs header has balanced left and right scroll padding and item gaps',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const _CartAwareMaterialApp(
            home: ProductDetailsView(
              initialProduct: ProductTestFixtures.follicleSerum,
            ),
          ),
        );
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();

        final tabScrollViewFinder = find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal &&
              w.padding == const EdgeInsets.symmetric(horizontal: 16),
        );
        expect(tabScrollViewFinder, findsOneWidget);

        final scrollView = tester.widget<SingleChildScrollView>(
          tabScrollViewFinder,
        );
        expect(scrollView.padding, const EdgeInsets.symmetric(horizontal: 16));
        expect(scrollView.physics, isA<BouncingScrollPhysics>());

        // Switch tabs
        await tester.ensureVisible(find.text('Ingredients'));
        await tester.tap(find.text('Ingredients'));
        await tester.pumpAndSettle();
        expect(find.text('Ingredients'), findsOneWidget);
      },
    );

    testWidgets(
      'empty product sections explain when catalog details are missing',
      (tester) async {
        final product = ProductItem(
          id: 'empty-info-product',
          name: 'Catalog Test Product',
          subtitle: '',
          category: 'Care',
          rating: 0,
          reviewsCount: 0,
          inStock: true,
          images: const [],
          supplyPlans: const [
            ProductSupplyPlan(
              title: '1 Month',
              subtitle: '',
              price: 499,
              mrp: 499,
            ),
          ],
          benefits: const [],
          ingredients: const [],
          usageSteps: const [],
          clinicalMetrics: const [],
        );
        final cubit = ProductDetailsCubit(initialProduct: product);
        await tester.pumpWidget(
          _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
        );
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Benefit details are not available for this product yet.'),
          findsOneWidget,
        );
        cubit.selectTab(1);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Ingredient details are not available for this product yet.',
          ),
          findsOneWidget,
        );
        cubit.selectTab(2);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Usage instructions are not available for this product yet.',
          ),
          findsOneWidget,
        );
        cubit.selectTab(3);
        await tester.pumpAndSettle();
        expect(
          find.text('Clinical results are not available for this product yet.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'placeholder ingredient purpose and unitless concentration are hidden',
      (tester) async {
        final product = ProductItem(
          id: 'placeholder-info-product',
          name: 'Catalog Test Product',
          subtitle: '',
          category: 'Care',
          rating: 0,
          reviewsCount: 0,
          inStock: true,
          images: const [],
          supplyPlans: const [
            ProductSupplyPlan(
              title: '1 Month',
              subtitle: '',
              price: 499,
              mrp: 499,
            ),
          ],
          benefits: const [],
          ingredients: const [
            ProductIngredientItem(
              name: 'Biotin',
              concentration: '2',
              purpose: 'jdjdjd',
            ),
          ],
          usageSteps: const [],
          clinicalMetrics: const [],
        );
        final cubit = ProductDetailsCubit(initialProduct: product);
        cubit.selectTab(1);
        await tester.pumpWidget(
          _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
        );
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();

        expect(find.text('Biotin'), findsOneWidget);
        expect(find.text('jdjdjd'), findsNothing);
        expect(
          find.byKey(const ValueKey('ingredient-concentration-2')),
          findsNothing,
        );
      },
    );

    testWidgets('product page does not show unverified catalog claims', (
      tester,
    ) async {
      final cubit = ProductDetailsCubit(
        initialProduct: ProductTestFixtures.follicleSerum,
      );
      await tester.pumpWidget(
        _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
      );

      expect(find.textContaining('Demo catalog'), findsNothing);
      expect(find.textContaining('Doctor Recommended'), findsNothing);
      expect(find.textContaining('Doctor Approved'), findsNothing);
      expect(find.textContaining('Vegan'), findsNothing);
      expect(find.textContaining('90-Day Results Guarantee'), findsNothing);
      expect(
        find.textContaining('Authentic Formulation Guaranteed'),
        findsNothing,
      );
    });

    testWidgets(
      'share control sends product information to the native share sheet',
      (tester) async {
        final originalPlatform = SharePlatform.instance;
        final fakePlatform = _FakeSharePlatform();
        SharePlatform.instance = fakePlatform;
        addTearDown(() => SharePlatform.instance = originalPlatform);

        final cubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
        );
        await tester.pumpWidget(
          _CartAwareMaterialApp(home: ProductDetailsView(cubit: cubit)),
        );

        await tester.tap(find.bySemanticsLabel('Share product'));
        await tester.pumpAndSettle();

        expect(fakePlatform.lastParams, isNotNull);
        expect(fakePlatform.lastParams!.subject, 'Follicle Booster Serum');
        expect(
          fakePlatform.lastParams!.text,
          contains('Follicle Booster Serum'),
        );
        expect(fakePlatform.lastParams!.text, contains('Starting at ₹'));
        expect(
          fakePlatform.lastParams!.text,
          contains('https://drhairindia.com'),
        );
      },
    );

    testWidgets(
      'failed shipping quote does not save PIN and shows a safe message',
      (tester) async {
        await AppLocalCache.instance.clearAll();
        final commerce = _FakeCommerceRemoteDataSource(shouldFail: true);
        final cubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
        );
        await tester.pumpWidget(
          _CartAwareMaterialApp(
            home: ProductDetailsView(
              cubit: cubit,
              commerceDataSource: commerce,
            ),
          ),
        );
        await tester.ensureVisible(find.text('Delivery & Availability'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, '222222');
        await tester.tap(find.text('Check'));
        await tester.pumpAndSettle();

        expect(commerce.quoteCalls, 1);
        expect(PincodeDeliveryService.getSavedPincode(), isNull);
        expect(
          find.text(
            'Delivery estimates are temporarily unavailable. Please try again later or contact support.',
          ),
          findsOneWidget,
        );
        expect(find.text('internal configuration detail'), findsNothing);
      },
    );

    testWidgets(
      'successful shipping quote remembers PIN and displays courier',
      (tester) async {
        await AppLocalCache.instance.clearAll();
        final commerce = _FakeCommerceRemoteDataSource();
        final cubit = ProductDetailsCubit(
          initialProduct: ProductTestFixtures.follicleSerum,
        );
        await tester.pumpWidget(
          _CartAwareMaterialApp(
            home: ProductDetailsView(
              cubit: cubit,
              commerceDataSource: commerce,
            ),
          ),
        );
        await tester.ensureVisible(find.text('Delivery & Availability'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, '333333');
        await tester.tap(find.text('Check'));
        await tester.pumpAndSettle();

        expect(commerce.quoteCalls, 1);
        expect(PincodeDeliveryService.getSavedPincode(), '333333');
        expect(find.textContaining('Test Courier'), findsOneWidget);
      },
    );
  });
}
