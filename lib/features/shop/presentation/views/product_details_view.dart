import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_urls.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/routes/app_destination.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/custom_cached_image.dart';
import '../../data/services/pincode_delivery_service.dart';
import '../../data/datasources/commerce_remote_data_source.dart';
import '../viewmodels/cart_cubit.dart';
import '../viewmodels/product_details_cubit.dart';
import '../viewmodels/product_details_state.dart';

class ProductDetailsView extends StatelessWidget {
  final ProductDetailsCubit? cubit;
  final ProductItem? initialProduct;
  final String? productId;
  final bool fetchProductDetails;
  final bool fetchRecommendations;
  final CommerceRemoteDataSource? commerceDataSource;

  const ProductDetailsView({
    super.key,
    this.cubit,
    this.initialProduct,
    this.productId,
    this.fetchProductDetails = false,
    this.fetchRecommendations = false,
    this.commerceDataSource,
  });

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider<ProductDetailsCubit>.value(
        value: cubit!,
        child: _ProductDetailsContent(commerceDataSource: commerceDataSource),
      );
    }
    return BlocProvider<ProductDetailsCubit>(
      create: (_) => ProductDetailsCubit(
        initialProduct: initialProduct,
        productId: productId,
        fetchProductDetails: fetchProductDetails,
        fetchRecommendations: fetchRecommendations,
      ),
      child: _ProductDetailsContent(commerceDataSource: commerceDataSource),
    );
  }
}

class _ProductDetailsContent extends StatefulWidget {
  final CommerceRemoteDataSource? commerceDataSource;

  const _ProductDetailsContent({this.commerceDataSource});

  @override
  State<_ProductDetailsContent> createState() => _ProductDetailsContentState();
}

class _ProductDetailsContentState extends State<_ProductDetailsContent>
    with SingleTickerProviderStateMixin {
  late final PageController _imagePageController;
  late final AnimationController _heartAnimController;
  late final Animation<double> _heartScale;
  bool _isProgrammaticScroll = false;

  final List<String> _tabs = const [
    'Benefits',
    'Ingredients',
    'How to Use',
    'Sample Results',
    'Reviews',
  ];

  @override
  void initState() {
    super.initState();
    _imagePageController = PageController();
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _heartScale =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3), weight: 50),
          TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
        ]).animate(
          CurvedAnimation(parent: _heartAnimController, curve: Curves.easeOut),
        );
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    _heartAnimController.dispose();
    super.dispose();
  }

  Future<void> _onShare(ProductItem product) async {
    HapticFeedback.lightImpact();
    final plan = product.supplyPlans.isEmpty ? null : product.supplyPlans.first;
    final price = plan == null ? '' : '\nStarting at ₹${plan.price}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              '${product.name}$price\n${product.subtitle}\n${AppUrls.websiteUrl}',
          subject: product.name,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      AppToast.show(
        context,
        const SnackBar(
          content: Text('Unable to share this product right now.'),
        ),
      );
    }
  }

  void _openFullscreenViewer(BuildContext context, ProductDetailsState state) {
    final cubit = context.read<ProductDetailsCubit>();
    cubit.setFullscreen(true);
    _FullscreenGalleryViewer.show(
      context,
      images: state.images,
      initialIndex: state.activeImageIndex,
    ).then((newIndex) {
      if (mounted) {
        cubit.setFullscreen(false);
        if (newIndex != null && newIndex != state.activeImageIndex) {
          _onThumbnailTap(newIndex, cubit);
        }
      }
    });
  }

  void _onThumbnailTap(int index, ProductDetailsCubit cubit) {
    cubit.selectImage(index);
    if (_imagePageController.hasClients &&
        _imagePageController.page?.round() != index) {
      _isProgrammaticScroll = true;
      _imagePageController
          .animateToPage(
            index,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          )
          .then((_) => _isProgrammaticScroll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductDetailsCubit, ProductDetailsState>(
      listenWhen: (previous, current) =>
          previous.isFavorite != current.isFavorite ||
          previous.activeImageIndex != current.activeImageIndex,
      listener: (context, state) {
        if (!_isProgrammaticScroll &&
            _imagePageController.hasClients &&
            _imagePageController.page?.round() != state.activeImageIndex) {
          _imagePageController.animateToPage(
            state.activeImageIndex,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          );
        }
      },
      builder: (context, state) {
        if (state.hasLoadError && !state.isNotFound) {
          final cubit = context.read<ProductDetailsCubit>();
          return Scaffold(
            appBar: AppBar(title: const Text('Product details unavailable')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'We could not load this product. Check your connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: cubit.retryLoad,
                      icon: const Icon(LucideIcons.refreshCw),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (state.isNotFound) {
          return Scaffold(
            appBar: AppBar(title: const Text('Product unavailable')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('This product is no longer available.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go(RouteNames.products),
                    child: const Text('Browse products'),
                  ),
                ],
              ),
            ),
          );
        }

        final cubit = context.read<ProductDetailsCubit>();
        final product = state.product;
        final suggestions = state.recommendedProducts;
        final heroHeight = (MediaQuery.sizeOf(context).height * 0.36)
            .clamp(240.0, 320.0)
            .toDouble();

        return Skeletonizer(
          enabled: state.isLoading,
          effect: const ShimmerEffect(
            baseColor: Color(0xFFF1F5F9),
            highlightColor: Color(0xFFFFFFFF),
            duration: Duration(milliseconds: 1100),
          ),
          containersColor: Colors.white,
          child: Scaffold(
            backgroundColor: Colors.white,
            body: RefreshIndicator(
              color: AppColors.primary,
              backgroundColor: Colors.white,
              displacement: 60,
              edgeOffset: 0,
              onRefresh: () async {
                HapticFeedback.lightImpact();
                await cubit.refreshProduct();
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // Clean Pinned App Bar
                  SliverAppBar(
                    pinned: true,
                    surfaceTintColor: Colors.white,
                    elevation: 0,
                    scrolledUnderElevation: 0.5,
                    backgroundColor: Colors.white,
                    leading: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Semantics(
                        label: 'Go back',
                        button: true,
                        child: _buildHeaderIconButton(
                          icon: LucideIcons.arrowLeft,
                          tooltip: 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                    actions: [
                      Semantics(
                        label: state.isFavorite
                            ? 'Remove from wishlist'
                            : 'Add to wishlist',
                        button: true,
                        child: ScaleTransition(
                          scale: _heartScale,
                          child: _buildHeaderIconButton(
                            icon: state.isFavorite
                                ? Icons.favorite
                                : LucideIcons.heart,
                            iconColor: state.isFavorite
                                ? AppColors.danger
                                : AppColors.primaryDark,
                            tooltip: 'Wishlist',
                            onTap: () {
                              cubit.toggleFavorite();
                              if (!MediaQuery.disableAnimationsOf(context)) {
                                _heartAnimController.forward(from: 0.0);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        label: 'Share product',
                        button: true,
                        child: _buildHeaderIconButton(
                          icon: LucideIcons.share2,
                          tooltip: 'Share',
                          onTap: () => _onShare(product),
                        ),
                      ),

                      Semantics(
                        label: 'Notifications',
                        button: true,
                        child: _buildHeaderIconButton(
                          icon: LucideIcons.bell,
                          tooltip: 'Notifications',
                          onTap: () => context.push(RouteNames.notifications),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                  ),

                  // Hero Image Gallery with Zoom trigger and Thumbnails
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.white,
                      child: Column(
                        children: [
                          // Image PageView with Tap to Zoom
                          SizedBox(
                            height: heroHeight,
                            child: Stack(
                              children: [
                                Semantics(
                                  label:
                                      'Product image, tap to view fullscreen',
                                  button: true,
                                  child: GestureDetector(
                                    onTap: () =>
                                        _openFullscreenViewer(context, state),
                                    child: PageView.builder(
                                      controller: _imagePageController,
                                      itemCount: state.images.length,
                                      onPageChanged: (index) {
                                        if (!_isProgrammaticScroll) {
                                          cubit.selectImage(index);
                                        }
                                      },
                                      itemBuilder: (context, index) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          child: Hero(
                                            tag:
                                                'product_image_${product.id}_$index',
                                            child: CustomCachedImage(
                                              imageUrl: state.images[index],
                                              fit: BoxFit.contain,
                                              width: double.infinity,
                                              height: double.infinity,
                                              borderRadius: 0,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                // Fullscreen zoom indicator button
                                Positioned(
                                  bottom: 12,
                                  right: 16,
                                  child: Semantics(
                                    label: 'Open fullscreen image viewer',
                                    button: true,
                                    child: Material(
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                      shape: const CircleBorder(),
                                      elevation: 2,
                                      shadowColor: Colors.black26,
                                      child: IconButton(
                                        icon: const Icon(
                                          LucideIcons.maximize2,
                                          size: 18,
                                          color: AppColors.primaryDark,
                                        ),
                                        tooltip: 'View fullscreen',
                                        onPressed: () => _openFullscreenViewer(
                                          context,
                                          state,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Restrained Tappable Thumbnail Strip
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16, top: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(state.images.length, (
                                index,
                              ) {
                                final isSelected =
                                    state.activeImageIndex == index;
                                return Semantics(
                                  label: 'Select image ${index + 1}',
                                  button: true,
                                  selected: isSelected,
                                  child: GestureDetector(
                                    onTap: () => _onThumbnailTap(index, cubit),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                      ),
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border(
                                          top: BorderSide(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                            width: isSelected ? 2.0 : 1.0,
                                          ),
                                          bottom: BorderSide(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                            width: isSelected ? 2.0 : 1.0,
                                          ),
                                        ),
                                        color: Colors.white,
                                      ),
                                      // padding: const EdgeInsets.all(2),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: CustomCachedImage(
                                          imageUrl: state.images[index],
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Product Info & Selection Section
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.category.trim().isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary5,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Text(
                                product.category.trim(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],

                          // Product Title
                          Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Subtitle
                          Text(
                            product.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.secondaryDark,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (product.subtitle.trim().isNotEmpty)
                            const SizedBox(height: 14),

                          // Rating & Stock Row (Wrap prevents any overflow on small devices)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (product.rating > 0 &&
                                  product.reviewsCount > 0)
                                InkWell(
                                  onTap: () => cubit.selectTab(4),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary5,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          LucideIcons.star,
                                          color: AppColors.starGold,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${product.rating}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '(${product.reviewsCount} reviews)',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.check,
                                      color: AppColors.success,
                                      size: 13,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'In Stock',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Price and Discount
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '₹${state.selectedSupplyPlan.packagePrice}',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primaryDark,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                'MRP ₹${state.selectedSupplyPlan.packageMrp}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.lineThrough,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.15,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Save ${state.discountPercentage}%',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Price and availability are confirmed at checkout.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Supply Plan Selection
                          // Supply Plan Selection Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Choose a supply plan',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Plans 3-Card Row
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: List.generate(state.supplyPlans.length, (
                              index,
                            ) {
                              final plan = state.supplyPlans[index];
                              final isSelected =
                                  state.selectedSupplyIndex == index;

                              return Expanded(
                                child: Semantics(
                                  label:
                                      '${plan.selectionTitle} supply, ₹${plan.packagePrice}, MRP ₹${plan.packageMrp}. ${plan.packageQuantity} ${plan.packageQuantity == 1 ? 'pack' : 'packs'} of ${plan.title}. ${isSelected ? 'Selected' : 'Not selected'}',
                                  button: true,
                                  selected: isSelected,
                                  child: GestureDetector(
                                    onTap: () => cubit.selectSupplyPlan(index),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      margin: EdgeInsets.only(
                                        right:
                                            index < state.supplyPlans.length - 1
                                            ? 8
                                            : 0,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border(
                                          top: BorderSide(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                            width: isSelected ? 2.0 : 1.0,
                                          ),
                                        ),
                                        boxShadow: [
                                          if (isSelected)
                                            BoxShadow(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.12),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            )
                                          else
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.02,
                                              ),
                                              blurRadius: 4,
                                              offset: const Offset(0, 1),
                                            ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // API plans or quantity-backed monthly options.
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              plan.selectionTitle,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: isSelected
                                                    ? AppColors.primaryDark
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),

                                          const SizedBox(height: 8),

                                          // Price
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              '₹${plan.packagePrice}',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w900,
                                                color: isSelected
                                                    ? AppColors.primaryDark
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),

                                          // MRP (Strikethrough)
                                          if (plan.packageMrp >
                                              plan.packagePrice)
                                            Text(
                                              '₹${plan.packageMrp}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textMuted,
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                            )
                                          else
                                            const SizedBox(height: 14),
                                          const SizedBox(height: 4),

                                          // Monthly Breakdown Chip
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? AppColors.primary
                                                        .withValues(alpha: 0.08)
                                                  : const Color(0xFFF8FAFC),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '₹${plan.monthlyPrice}/mo',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: isSelected
                                                    ? AppColors.primary
                                                    : AppColors.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          if (state.supplyPlans.any(
                            (plan) => plan.packageQuantity > 1,
                          )) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Multi-month options include multiple monthly packs. Final price and stock are verified at checkout.',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          const SizedBox(height: 18),
                          _PincodeDeliveryCard(
                            productId: product.id,
                            plan: state.selectedSupplyPlan.title,
                            quantity: state.selectedSupplyPlan.packageQuantity,
                            commerceDataSource: widget.commerceDataSource,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Interactive Tabs Header (Edge-to-edge scroll with 16px left and right content insets)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24, bottom: 16),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: List.generate(_tabs.length, (index) {
                            final isTabSelected = state.activeTab == index;
                            return Padding(
                              padding: EdgeInsets.only(
                                right: index < _tabs.length - 1 ? 8 : 0,
                              ),
                              child: Semantics(
                                label: '${_tabs[index]} tab',
                                selected: isTabSelected,
                                button: true,
                                child: GestureDetector(
                                  onTap: () => cubit.selectTab(index),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isTabSelected
                                          ? AppColors.primary
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isTabSelected
                                            ? AppColors.primary
                                            : AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      _tabs[index],
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isTabSelected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isTabSelected
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),

                  // Tab Content Body & Suggested Products
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Tab Content Body
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _buildTabContent(
                              state.activeTab,
                              product,
                              state,
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Category-matched, API-backed suggestions.
                          if (product.category.trim().isNotEmpty) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Recommended for you',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'More in ${product.category}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () =>
                                      context.push(RouteNames.products),
                                  child: const Text('Shop more'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AnimatedSwitcher(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              child: (state.isLoadingRecommendations
                                  ? const SizedBox(
                                      key: ValueKey('related-products-loading'),
                                      height: 72,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : state.recommendationsError != null
                                  ? _InlineProductError(
                                      key: const ValueKey(
                                        'related-products-error',
                                      ),
                                      message: state.recommendationsError!,
                                      onRetry: () => cubit.loadRecommendations(
                                        forceRefresh: true,
                                      ),
                                    )
                                  : suggestions.isEmpty
                                  ? const Text(
                                      'No other in-stock products in this category yet.',
                                      key: ValueKey('related-products-empty'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    )
                                  : SizedBox(
                                      key: const ValueKey(
                                        'related-products-loaded',
                                      ),
                                      height: 215,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: suggestions.length,
                                        separatorBuilder: (context, index) =>
                                            const SizedBox(width: 12),
                                        itemBuilder: (context, index) {
                                          final item = suggestions[index];
                                          return _SuggestedProductCard(
                                            product: item,
                                            onTap: () {
                                              context.push(
                                                AppDestination.product(item.id)
                                                        .location ??
                                                    RouteNames.products,
                                              );
                                            },
                                          );
                                        },
                                      ),
                                    )),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            extendBody: true,
            // Purchase action stays compact until the selected product is in the cart.
            bottomNavigationBar: SafeArea(
              top: false,
              bottom: true,
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Builder(
                builder: (context) {
                  final cart = context.read<CartCubit?>();
                  Widget buildBottomBar(
                    BuildContext barContext, [
                    CartState? cartState,
                  ]) {
                    final cartQuantity =
                        cart?.quantityFor(
                          product.id,
                          state.selectedSupplyPlan.title,
                        ) ??
                        0;
                    final quantity = cartQuantity > 0
                        ? cartQuantity
                        : state.quantity *
                              state.selectedSupplyPlan.packageQuantity;
                    final isInCart =
                        cartQuantity > 0 ||
                        (cart == null && state.isAddedToCart);
                    final total = state.currentUnitPrice * quantity;
                    final reduceMotion = MediaQuery.disableAnimationsOf(
                      barContext,
                    );

                    return AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isInCart
                              ? const Color(0xFF86EFAC).withValues(alpha: 0.8)
                              : const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isInCart
                                ? const Color(0x1810B981)
                                : Colors.black.withValues(alpha: 0.08),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: AnimatedSize(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.center,
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 320),
                          reverseDuration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            final curved = CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutCubic,
                              reverseCurve: Curves.easeInCubic,
                            );
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(
                                  begin: 0.94,
                                  end: 1.0,
                                ).animate(curved),
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.10),
                                    end: Offset.zero,
                                  ).animate(curved),
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: isInCart
                              ? Row(
                                  key: const ValueKey('product-added-controls'),
                                  children: [
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            transitionBuilder:
                                                (
                                                  child,
                                                  animation,
                                                ) => FadeTransition(
                                                  opacity: animation,
                                                  child: SlideTransition(
                                                    position:
                                                        Tween<Offset>(
                                                          begin: const Offset(
                                                            0,
                                                            0.25,
                                                          ),
                                                          end: Offset.zero,
                                                        ).animate(
                                                          CurvedAnimation(
                                                            parent: animation,
                                                            curve: Curves
                                                                .easeOutCubic,
                                                          ),
                                                        ),
                                                    child: child,
                                                  ),
                                                ),
                                            child: Text(
                                              '₹$total',
                                              key: ValueKey('total-$total'),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.primaryDark,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.3,
                                              ),
                                            ),
                                          ),
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            child: Text(
                                              'In cart · $cartQuantity monthly packs',
                                              key: ValueKey(
                                                'plan-${state.selectedSupplyPlan.title}',
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.secondaryDark,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Delete item icon
                                    Material(
                                      borderRadius: BorderRadius.circular(40),
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(40),
                                        onTap: () {
                                          final lineId = CartCubit.lineId(
                                            product.id,
                                            state.selectedSupplyPlan.title,
                                          );
                                          cart?.remove(lineId);
                                          cubit.removeFromCart();
                                          HapticFeedback.lightImpact();
                                        },
                                        child: Container(
                                          width: 42,
                                          height: 42,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF2F2),
                                            borderRadius: BorderRadius.circular(
                                              40,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFFECACA),
                                            ),
                                          ),
                                          child: const Icon(
                                            LucideIcons.trash2,
                                            size: 17,
                                            color: Color(0xFFEF4444),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Cart icon
                                    Material(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(40),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(40),
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          context.push(RouteNames.cart);
                                        },
                                        child: Container(
                                          width: 42,
                                          height: 42,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              40,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: const Icon(
                                            LucideIcons.shoppingBag,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : SizedBox(
                                  key: const ValueKey('add-product-button'),
                                  width: double.infinity,
                                  height: 46,
                                  child: FilledButton.icon(
                                    onPressed:
                                        product.inStock &&
                                            state.supplyPlans.isNotEmpty &&
                                            cart != null
                                        ? () {
                                            cart.addProduct(
                                              product: product,
                                              plan: state.selectedSupplyPlan,
                                              quantity:
                                                  state.quantity *
                                                  state
                                                      .selectedSupplyPlan
                                                      .packageQuantity,
                                            );
                                            cubit.addToCart();
                                            HapticFeedback.lightImpact();
                                          }
                                        : null,
                                    icon: const Icon(
                                      LucideIcons.shoppingBag,
                                      size: 17,
                                    ),
                                    label: AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      transitionBuilder: (child, animation) =>
                                          FadeTransition(
                                            opacity: animation,
                                            child: SlideTransition(
                                              position: Tween<Offset>(
                                                begin: const Offset(0, 0.2),
                                                end: Offset.zero,
                                              ).animate(animation),
                                              child: child,
                                            ),
                                          ),
                                      child: Text(
                                        !product.inStock
                                            ? 'Currently unavailable'
                                            : state.supplyPlans.isEmpty
                                            ? 'Purchase options unavailable'
                                            : cart == null
                                            ? 'Cart unavailable'
                                            : 'Add to cart · ₹${state.totalPrice}',
                                        key: ValueKey(
                                          'add-label-${state.totalPrice}',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor: AppColors.border,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    );
                  }

                  if (cart != null) {
                    return BlocBuilder<CartCubit, CartState>(
                      bloc: cart,
                      builder: buildBottomBar,
                    );
                  }
                  return buildBottomBar(context);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    Color? iconColor,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon, size: 22, color: iconColor ?? AppColors.primaryDark),
        tooltip: tooltip,
        onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: const EdgeInsets.all(5),
      ),
    );
  }

  Widget _buildTabContent(
    int tabIndex,
    ProductItem product,
    ProductDetailsState state,
  ) {
    switch (tabIndex) {
      case 0: // Benefits
        if (product.benefits.isEmpty) {
          return _buildEmptyProductInfo('Benefit details');
        }
        return Column(
          key: const ValueKey('benefits_tab'),
          children: product.benefits.map((benefit) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.check,
                      color: AppColors.primary,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          benefit.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          benefit.description,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryDark,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );

      case 1: // Ingredients
        final ingredients = product.ingredients.where((ingredient) {
          return _hasCatalogText(ingredient.name);
        }).toList();
        if (ingredients.isEmpty) {
          return _buildEmptyProductInfo('Ingredient details');
        }
        return Column(
          key: const ValueKey('ingredients_tab'),
          children: ingredients.map((ing) {
            final purpose = _hasCatalogText(ing.purpose)
                ? ing.purpose.trim()
                : '';
            final concentration = _hasConcentrationUnit(ing.concentration)
                ? ing.concentration.trim()
                : '';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ing.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        if (purpose.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            purpose,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.secondaryDark,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (concentration.isNotEmpty)
                    Container(
                      key: ValueKey('ingredient-concentration-$concentration'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary5,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        concentration,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
        );

      case 2: // How to Use
        if (product.usageSteps.isEmpty) {
          return _buildEmptyProductInfo('Usage instructions');
        }
        return Column(
          key: const ValueKey('how_to_use_tab'),
          children: product.usageSteps.map((step) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      '${step.step}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.description,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryDark,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );

      case 3: // Sample Results
        if (product.clinicalMetrics.isEmpty) {
          return _buildEmptyProductInfo('Clinical results');
        }
        return Column(
          key: const ValueKey('clinical_tab'),
          children: product.clinicalMetrics.map((metric) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Text(
                    metric.percentage,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.claim,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          metric.source,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );

      case 4: // Product Reviews
        return _buildProductReviewsTab(product, state);

      default:
        return _buildEmptyProductInfo('Product details');
    }
  }

  Widget _buildProductReviewsTab(
    ProductItem product,
    ProductDetailsState state,
  ) {
    if (state.isLoadingProductReviews) {
      return const SizedBox(
        key: ValueKey('product-reviews-loading'),
        height: 120,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (state.productReviewsError != null) {
      return _InlineProductError(
        key: const ValueKey('product-reviews-error'),
        message: state.productReviewsError!,
        onRetry: () => context.read<ProductDetailsCubit>().loadProductReviews(
          forceRefresh: true,
        ),
      );
    }

    final heading = Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.star, color: AppColors.starGold, size: 22),
          const SizedBox(width: 9),
          Text(
            product.rating > 0 ? product.rating.toStringAsFixed(1) : '—',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              product.reviewsCount > 0
                  ? '${product.reviewsCount} product ratings'
                  : 'Ratings and verified reviews',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh product reviews',
            onPressed: () => context
                .read<ProductDetailsCubit>()
                .loadProductReviews(forceRefresh: true),
            icon: const Icon(LucideIcons.refreshCw, size: 16),
          ),
        ],
      ),
    );

    if (state.productReviews.isEmpty) {
      return Column(
        key: const ValueKey('product-reviews-empty'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          _buildEmptyProductInfo('Approved reviews for this product'),
        ],
      );
    }

    return Column(
      key: const ValueKey('product-reviews-loaded'),
      children: [
        heading,
        for (final review in state.productReviews)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        review.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    if (review.verified) ...[
                      const Icon(
                        LucideIcons.badgeCheck,
                        color: AppColors.success,
                        size: 15,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Verified',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      LucideIcons.star,
                      size: 14,
                      color: index < review.rating
                          ? AppColors.starGold
                          : AppColors.border,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  review.comment,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyProductInfo(String section) => Container(
    key: ValueKey('empty_${section.toLowerCase().replaceAll(' ', '_')}'),
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Text(
      '$section are not available for this product yet.',
      style: const TextStyle(
        fontSize: 12,
        color: AppColors.textSecondary,
        height: 1.4,
      ),
    ),
  );

  bool _hasCatalogText(String value) {
    final normalized = value.trim().toLowerCase();
    return normalized.isNotEmpty &&
        !const {
          'n/a',
          'na',
          'none',
          'null',
          '-',
          'test',
          'sample',
          'todo',
          'jdjdjd',
          'placeholder',
          'lorem ipsum',
        }.contains(normalized);
  }

  bool _hasConcentrationUnit(String value) =>
      _hasCatalogText(value) && RegExp(r'[a-zA-Z%]').hasMatch(value);
}

class _SuggestedProductCard extends StatelessWidget {
  final ProductItem product;
  final VoidCallback onTap;

  const _SuggestedProductCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          'Suggested product: ${product.name}, price ₹${product.supplyPlans.first.price}',
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 150,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 95,
                  width: double.infinity,
                  child: product.images.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFFF1F5F9),
                          child: Icon(
                            LucideIcons.image,
                            color: AppColors.textMuted,
                          ),
                        )
                      : CustomCachedImage(
                          imageUrl: product.images.first,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                product.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '₹${product.supplyPlans.first.price}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  if (product.rating > 0 && product.reviewsCount > 0)
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.star,
                          size: 11,
                          color: AppColors.starGold,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${product.rating}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineProductError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineProductError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          message,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ),
      TextButton(onPressed: onRetry, child: const Text('Retry')),
    ],
  );
}

class _FullscreenGalleryViewer extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  const _FullscreenGalleryViewer({
    required this.images,
    required this.initialIndex,
  });

  static Future<int?> show(
    BuildContext context, {
    required List<String> images,
    required int initialIndex,
  }) {
    return Navigator.of(context).push<int>(
      PageRouteBuilder<int>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black,
        pageBuilder: (context, anim, secondaryAnim) {
          return FadeTransition(
            opacity: anim,
            child: _FullscreenGalleryViewer(
              images: images,
              initialIndex: initialIndex,
            ),
          );
        },
      ),
    );
  }

  @override
  State<_FullscreenGalleryViewer> createState() =>
      _FullscreenGalleryViewerState();
}

class _FullscreenGalleryViewerState extends State<_FullscreenGalleryViewer> {
  late final PageController _controller;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              PageView.builder(
                controller: _controller,
                itemCount: widget.images.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  return InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Center(
                      child: CustomCachedImage(
                        imageUrl: widget.images[index],
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: 0,
                      ),
                    ),
                  );
                },
              ),

              // Header bar with close button & counter
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      label: 'Close fullscreen view',
                      button: true,
                      child: IconButton(
                        icon: const Icon(
                          LucideIcons.x,
                          color: Colors.white,
                          size: 24,
                        ),
                        tooltip: 'Close',
                        onPressed: () =>
                            Navigator.of(context).pop(_currentIndex),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_currentIndex + 1} of ${widget.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PincodeDeliveryCard extends StatefulWidget {
  final String productId;
  final String plan;
  final int quantity;
  final CommerceRemoteDataSource? commerceDataSource;

  const _PincodeDeliveryCard({
    required this.productId,
    required this.plan,
    this.quantity = 1,
    this.commerceDataSource,
  });

  @override
  State<_PincodeDeliveryCard> createState() => _PincodeDeliveryCardState();
}

class _PincodeDeliveryCardState extends State<_PincodeDeliveryCard> {
  late final TextEditingController _controller;
  late final CommerceRemoteDataSource _commerce;
  static final Map<String, _CachedShippingQuote> _quoteCache = {};
  static const _quoteCacheLifetime = Duration(minutes: 5);
  Map<String, dynamic>? _quote;
  String? _error;
  bool _loading = false;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _commerce = widget.commerceDataSource ?? CommerceRemoteDataSource();
    final saved = PincodeDeliveryService.getSavedPincode() ?? '';
    _controller = TextEditingController(text: saved);
    if (PincodeDeliveryService.isValidPincode(saved)) _checkPincode();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _PincodeDeliveryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId) {
      _quote = null;
      _checkPincode();
    } else if (oldWidget.plan != widget.plan ||
        oldWidget.quantity != widget.quantity) {
      _checkPincode();
    }
  }

  Future<void> _checkPincode({bool force = false}) async {
    final generation = ++_requestGeneration;
    final pin = _controller.text.trim();
    if (!PincodeDeliveryService.isValidPincode(pin)) {
      setState(() {
        _quote = null;
        _error = 'Enter a valid 6-digit PIN code.';
        _loading = false;
      });
      return;
    }

    final cacheKey = _quoteKey(pin);
    final cached = _quoteCache[cacheKey];
    if (!force && cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      setState(() {
        _quote = cached.quote;
        _error = null;
        _loading = false;
      });
      return;
    }
    _quoteCache.remove(cacheKey);

    HapticFeedback.lightImpact();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final quote = await _commerce.getShippingQuote(
        deliveryPincode: pin,
        paymentGateway: 'cashfree',
        items: [
          {
            'productId': widget.productId,
            'plan': widget.plan,
            'quantity': widget.quantity,
          },
        ],
      );
      if (!mounted || generation != _requestGeneration) return;
      _quoteCache[cacheKey] = _CachedShippingQuote(
        quote: quote,
        expiresAt: DateTime.now().add(_quoteCacheLifetime),
      );
      await PincodeDeliveryService.rememberPincode(pin);
      if (mounted) {
        setState(() {
          _quote = quote;
          _error = null;
        });
      }
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      final response = error is DioException && error.response?.data is Map
          ? error.response!.data as Map
          : const <dynamic, dynamic>{};
      final errorBody = response['error'] is Map
          ? response['error'] as Map
          : const <dynamic, dynamic>{};
      final code = (errorBody['code'] ?? response['code'])?.toString();
      final message = switch (code) {
        'SHIPROCKET_NOT_CONFIGURED' => 'Delivery estimates are temporarily unavailable. Please try again later or contact support.',
        'DELIVERY_UNAVAILABLE' =>
          'No courier is available for this PIN code and package.',
        _ =>
          errorBody['message']?.toString() ??
              response['message']?.toString() ??
              'Delivery quote is unavailable. Please try again later.',
      };
      if (mounted) {
        setState(() {
          _quote = null;
          _error = message;
        });
      }
    } finally {
      if (mounted && generation == _requestGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  String _quoteKey(String pin) =>
      '$pin\u001f${widget.productId}\u001f${widget.plan}\u001f${widget.quantity}\u001fcashfree';

  @override
  Widget build(BuildContext context) {
    final quote = _quote;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.mapPin,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Delivery & Availability',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (quote != null) ...[
            Row(
              children: [
                const Icon(
                  LucideIcons.truck,
                  size: 16,
                  color: Color(0xFF059669),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${quote['courier'] ?? 'Courier available'} • ₹${((quote['shipping_fee'] as num?) ?? 0).toStringAsFixed(0)}${(quote['estimated_delivery'] ?? '').toString().isNotEmpty ? ' • ${quote['estimated_delivery']}' : ''}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Live courier availability for ${quote['destination_pincode'] ?? _controller.text}. COD availability is confirmed at checkout.',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: TextField(
                      controller: _controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onSubmitted: (_) => _checkPincode(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.0,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter 6-digit Pincode',
                        hintStyle: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                          letterSpacing: 0,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        fillColor: Colors.white,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 42,
                  child: FilledButton(
                    onPressed: _loading ? null : _checkPincode,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Check',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CachedShippingQuote {
  final Map<String, dynamic> quote;
  final DateTime expiresAt;

  const _CachedShippingQuote({required this.quote, required this.expiresAt});
}
