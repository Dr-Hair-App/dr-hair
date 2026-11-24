import '../../data/models/product_model.dart';
import '../../../reviews/data/models/review_model.dart';

export '../../data/models/product_model.dart'
    show
        ProductSupplyPlan,
        ProductItem,
        ProductBenefitItem,
        ProductIngredientItem,
        ProductUsageStep,
        ProductClinicalMetric;

class ProductDetailsState {
  final ProductItem product;
  final int activeImageIndex;
  final int selectedSupplyIndex;
  final int quantity;
  final bool isFavorite;
  final int activeTab;
  final bool isAddedToCart;
  final bool isFullscreenOpen;
  final bool isLoading;
  final bool isNotFound;
  final bool hasLoadError;
  final List<ProductItem> recommendedProducts;
  final bool isLoadingRecommendations;
  final bool hasLoadedRecommendations;
  final String? recommendationsError;
  final List<ReviewModel> productReviews;
  final bool isLoadingProductReviews;
  final bool hasLoadedProductReviews;
  final String? productReviewsError;

  const ProductDetailsState({
    required this.product,
    this.activeImageIndex = 0,
    this.selectedSupplyIndex = 1,
    this.quantity = 1,
    this.isFavorite = false,
    this.activeTab = 0,
    this.isAddedToCart = false,
    this.isFullscreenOpen = false,
    this.isLoading = false,
    this.isNotFound = false,
    this.hasLoadError = false,
    this.recommendedProducts = const [],
    this.isLoadingRecommendations = false,
    this.hasLoadedRecommendations = false,
    this.recommendationsError,
    this.productReviews = const [],
    this.isLoadingProductReviews = false,
    this.hasLoadedProductReviews = false,
    this.productReviewsError,
  });

  factory ProductDetailsState.initial({
    ProductItem? product,
    bool isLoading = false,
    bool isNotFound = false,
  }) {
    final prod = product ?? ProductItem.empty;
    return ProductDetailsState(
      product: prod,
      selectedSupplyIndex: prod.supplyPlans.length > 1 ? 1 : 0,
      isLoading: isLoading,
      isNotFound: isNotFound,
      recommendedProducts: ProductItem.getSuggestedProducts(
        prod.id,
        category: prod.category,
      ),
      hasLoadedRecommendations: ProductItem.getSuggestedProducts(
        prod.id,
        category: prod.category,
      ).isNotEmpty,
    );
  }

  List<String> get images => product.images;
  List<ProductSupplyPlan> get supplyPlans =>
      ProductSupplyPlan.ensureThreePlans(product.supplyPlans);
  ProductSupplyPlan get selectedSupplyPlan {
    final plans = supplyPlans;
    if (plans.isEmpty) {
      return const ProductSupplyPlan(title: '', subtitle: '', price: 0, mrp: 0);
    }
    final index = selectedSupplyIndex.clamp(0, plans.length - 1);
    return plans[index];
  }

  int get currentUnitPrice => selectedSupplyPlan.price;
  int get currentUnitMrp => selectedSupplyPlan.mrp;
  int get totalPrice =>
      currentUnitPrice * selectedSupplyPlan.packageQuantity * quantity;
  int get totalSavings =>
      (currentUnitMrp - currentUnitPrice) *
      selectedSupplyPlan.packageQuantity *
      quantity;
  int get discountPercentage => currentUnitMrp > 0
      ? (((currentUnitMrp - currentUnitPrice) / currentUnitMrp) * 100).round()
      : 0;

  ProductDetailsState copyWith({
    ProductItem? product,
    int? activeImageIndex,
    int? selectedSupplyIndex,
    int? quantity,
    bool? isFavorite,
    int? activeTab,
    bool? isAddedToCart,
    bool? isFullscreenOpen,
    bool? isLoading,
    bool? isNotFound,
    bool? hasLoadError,
    List<ProductItem>? recommendedProducts,
    bool? isLoadingRecommendations,
    bool? hasLoadedRecommendations,
    String? recommendationsError,
    bool clearRecommendationsError = false,
    List<ReviewModel>? productReviews,
    bool? isLoadingProductReviews,
    bool? hasLoadedProductReviews,
    String? productReviewsError,
    bool clearProductReviewsError = false,
  }) {
    return ProductDetailsState(
      product: product ?? this.product,
      activeImageIndex: activeImageIndex ?? this.activeImageIndex,
      selectedSupplyIndex: selectedSupplyIndex ?? this.selectedSupplyIndex,
      quantity: quantity ?? this.quantity,
      isFavorite: isFavorite ?? this.isFavorite,
      activeTab: activeTab ?? this.activeTab,
      isAddedToCart: isAddedToCart ?? this.isAddedToCart,
      isFullscreenOpen: isFullscreenOpen ?? this.isFullscreenOpen,
      isLoading: isLoading ?? this.isLoading,
      isNotFound: isNotFound ?? this.isNotFound,
      hasLoadError: hasLoadError ?? this.hasLoadError,
      recommendedProducts: recommendedProducts ?? this.recommendedProducts,
      isLoadingRecommendations:
          isLoadingRecommendations ?? this.isLoadingRecommendations,
      hasLoadedRecommendations:
          hasLoadedRecommendations ?? this.hasLoadedRecommendations,
      recommendationsError: clearRecommendationsError
          ? null
          : recommendationsError ?? this.recommendationsError,
      productReviews: productReviews ?? this.productReviews,
      isLoadingProductReviews:
          isLoadingProductReviews ?? this.isLoadingProductReviews,
      hasLoadedProductReviews:
          hasLoadedProductReviews ?? this.hasLoadedProductReviews,
      productReviewsError: clearProductReviewsError
          ? null
          : productReviewsError ?? this.productReviewsError,
    );
  }
}
