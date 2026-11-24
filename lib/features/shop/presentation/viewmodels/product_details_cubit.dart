import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../reviews/data/datasources/review_remote_data_source.dart';
import '../../data/repositories/product_repository_impl.dart';
import '../../domain/repositories/product_repository.dart';
import 'product_details_state.dart';

class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  final ProductRepository _repository;
  final ReviewRemoteDataSource _reviewDataSource;
  final String? _initialProductId;

  ProductDetailsCubit({
    ProductItem? initialProduct,
    String? productId,
    bool fetchProductDetails = false,
    bool fetchRecommendations = false,
    ProductRepository? repository,
    ReviewRemoteDataSource? reviewDataSource,
    ProductDetailsState? initialState,
  }) : _repository = repository ?? ProductRepositoryImpl(),
       _reviewDataSource = reviewDataSource ?? ReviewRemoteDataSource(),
       _initialProductId = productId ?? initialProduct?.id,
       super(
         initialState ??
             ProductDetailsState.initial(
               product: initialProduct,
               isLoading: initialProduct == null && productId != null,
             ),
       ) {
    if (initialProduct == null && productId != null && productId.isNotEmpty) {
      loadProduct(productId);
    } else if (fetchProductDetails && _initialProductId != null) {
      unawaited(_hydrateProduct(_initialProductId));
    }
    if (fetchRecommendations && initialProduct != null) {
      unawaited(loadRecommendations(forceRefresh: true));
    }
  }

  /// Pull-to-refresh / slide-to-refresh handler for product details.
  Future<void> refreshProduct() async {
    final targetId = state.product.id.isNotEmpty
        ? state.product.id
        : _initialProductId;
    if (targetId == null || targetId.isEmpty) return;
    try {
      final product = await _repository.getProductById(
        targetId,
        forceRefresh: true,
      );
      if (product != null) {
        ProductItem.cacheProducts([product]);
        emit(
          state.copyWith(
            product: product,
            isLoading: false,
            isNotFound: false,
            hasLoadError: false,
          ),
        );
        unawaited(loadRecommendations(forceRefresh: true));
      } else if (!isClosed) {
        emit(
          state.copyWith(
            isLoading: false,
            isNotFound: true,
            hasLoadError: false,
          ),
        );
      }
    } catch (_) {
      if (!isClosed && state.product.id.isEmpty) {
        emit(state.copyWith(isLoading: false, hasLoadError: true));
      }
    }
  }

  Future<void> _hydrateProduct(String productId) async {
    try {
      final product = await _repository.getProductById(
        productId,
        forceRefresh: true,
      );
      if (isClosed) return;
      if (product == null) {
        emit(state.copyWith(isNotFound: true));
        return;
      }
      ProductItem.cacheProducts([product]);
      emit(
        state.copyWith(
          product: product,
          isLoading: false,
          isNotFound: false,
          hasLoadError: false,
        ),
      );
      unawaited(loadRecommendations(forceRefresh: true));
    } catch (_) {
      // Keep the already-rendered catalog card visible during network outages.
    }
  }

  Future<void> loadProduct(
    String productId, {
    bool forceRefresh = false,
  }) async {
    emit(
      state.copyWith(isLoading: true, isNotFound: false, hasLoadError: false),
    );
    try {
      final product = await _repository.getProductById(
        productId,
        forceRefresh: forceRefresh,
      );
      if (isClosed) return;
      if (product != null) {
        ProductItem.cacheProducts([product]);
        emit(
          state.copyWith(
            product: product,
            isLoading: false,
            isNotFound: false,
            hasLoadError: false,
            selectedSupplyIndex: product.supplyPlans.length > 1 ? 1 : 0,
          ),
        );
        unawaited(loadRecommendations(forceRefresh: true));
      } else {
        emit(
          state.copyWith(
            isLoading: false,
            isNotFound: true,
            hasLoadError: false,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isLoading: false,
            isNotFound: false,
            hasLoadError: true,
          ),
        );
      }
    }
  }

  Future<void> retryLoad() async {
    final id = state.product.id.isNotEmpty
        ? state.product.id
        : _initialProductId;
    if (id != null && id.isNotEmpty) {
      await loadProduct(id, forceRefresh: true);
    }
  }

  void selectImage(int index) {
    if (index >= 0 && index < state.images.length) {
      emit(state.copyWith(activeImageIndex: index));
    }
  }

  void selectSupplyPlan(int index) {
    if (index >= 0 && index < state.supplyPlans.length) {
      emit(state.copyWith(selectedSupplyIndex: index));
    }
  }

  void incrementQuantity() {
    if (state.quantity < 10) {
      emit(state.copyWith(quantity: state.quantity + 1));
    }
  }

  void decrementQuantity() {
    if (state.quantity > 1) {
      emit(state.copyWith(quantity: state.quantity - 1));
    }
  }

  void setQuantity(int quantity) {
    final next = quantity.clamp(1, 10).toInt();
    if (next != state.quantity) {
      emit(state.copyWith(quantity: next));
    }
  }

  void toggleFavorite() {
    emit(state.copyWith(isFavorite: !state.isFavorite));
  }

  void selectTab(int index) {
    emit(state.copyWith(activeTab: index));
    if (index == 4 &&
        !state.hasLoadedProductReviews &&
        !state.isLoadingProductReviews &&
        state.productReviewsError == null) {
      unawaited(loadProductReviews());
    }
  }

  Future<void> loadRecommendations({bool forceRefresh = false}) async {
    final product = state.product;
    final category = product.category.trim();
    if (product.id.isEmpty ||
        category.isEmpty ||
        state.isLoadingRecommendations) {
      return;
    }
    if (!forceRefresh && state.hasLoadedRecommendations) return;
    emit(
      state.copyWith(
        isLoadingRecommendations: true,
        clearRecommendationsError: true,
      ),
    );
    try {
      final result = await _repository.getProducts(
        category: category,
        page: 1,
        limit: 8,
        forceRefresh: forceRefresh,
      );
      if (isClosed) return;
      final products = result.items
          .where(
            (candidate) =>
                candidate.id != product.id &&
                candidate.inStock &&
                candidate.supplyPlans.isNotEmpty &&
                candidate.category.trim().toLowerCase() ==
                    category.toLowerCase(),
          )
          .toList(growable: false);
      ProductItem.cacheProducts(products);
      emit(
        state.copyWith(
          recommendedProducts: products,
          isLoadingRecommendations: false,
          hasLoadedRecommendations: true,
          clearRecommendationsError: true,
        ),
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isLoadingRecommendations: false,
            recommendationsError:
                'Recommended products could not be loaded. Please try again.',
          ),
        );
      }
    }
  }

  Future<void> loadProductReviews({bool forceRefresh = false}) async {
    final productId = state.product.id.trim();
    if (productId.isEmpty || state.isLoadingProductReviews) return;
    if (!forceRefresh && state.hasLoadedProductReviews) return;
    emit(
      state.copyWith(
        isLoadingProductReviews: true,
        clearProductReviewsError: true,
      ),
    );
    try {
      final reviews = await _reviewDataSource.getReviews(
        category: 'product',
        productId: productId,
        forceRefresh: forceRefresh,
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          productReviews: reviews
              .where((review) => review.productId == productId)
              .toList(growable: false),
          isLoadingProductReviews: false,
          hasLoadedProductReviews: true,
          clearProductReviewsError: true,
        ),
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isLoadingProductReviews: false,
            productReviewsError:
                'Product reviews could not be loaded. Please try again.',
          ),
        );
      }
    }
  }

  void addToCart() {
    emit(state.copyWith(isAddedToCart: true));
  }

  void removeFromCart() {
    emit(state.copyWith(isAddedToCart: false, quantity: 1));
  }

  void setFullscreen(bool isOpen) {
    emit(state.copyWith(isFullscreenOpen: isOpen));
  }
}
