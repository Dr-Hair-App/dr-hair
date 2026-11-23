import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/product_repository_impl.dart';
import '../../domain/repositories/product_repository.dart';
import 'product_details_state.dart';

class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  final ProductRepository _repository;
  final String? _initialProductId;

  ProductDetailsCubit({
    ProductItem? initialProduct,
    String? productId,
    bool fetchProductDetails = false,
    ProductRepository? repository,
    ProductDetailsState? initialState,
  }) : _repository = repository ?? ProductRepositoryImpl(),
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
