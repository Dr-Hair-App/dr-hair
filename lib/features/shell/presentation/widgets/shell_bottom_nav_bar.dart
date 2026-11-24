import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';

/// Floating navigation pill with a fluid sliding capsule indicator for active tabs.
class ShellBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final bool isHidden;
  final bool showBackground;
  final ValueChanged<int> onTabSelected;
  final VoidCallback? onCartPressed;
  final int cartItemCount;
  final int? cartSubtotal;
  final bool isShopEnabled;
  final bool isVideosEnabled;
  final VoidCallback? onShopPressed;

  const ShellBottomNavBar({
    super.key,
    required this.currentIndex,
    this.isHidden = false,
    this.showBackground = true,
    required this.onTabSelected,
    this.onCartPressed,
    this.cartItemCount = 0,
    this.cartSubtotal,
    this.isShopEnabled = false,
    this.isVideosEnabled = true,
    this.onShopPressed,
  });

  @override
  State<ShellBottomNavBar> createState() => _ShellBottomNavBarState();
}

class _ShellBottomNavBarState extends State<ShellBottomNavBar> {
  int? _pressedTabIndex;
  int _lastPillIndex = 0;

  int? _getPillIndex(int tabIndex) {
    if (widget.isVideosEnabled) {
      if (tabIndex >= 0 && tabIndex <= 3) {
        return tabIndex;
      }
      return null;
    }
    // When videos tab is hidden (3 visible tabs: 0: Home, 1: Reviews, 3: Profile)
    if (tabIndex == 0) return 0;
    if (tabIndex == 1) return 1;
    if (tabIndex == 3) return 2;
    return null;
  }

  void _handleTabTap(int index) {
    HapticFeedback.selectionClick();
    widget.onTabSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final Duration motionDuration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 360);
    final double barHeight = isIOS ? 53 : 55;

    final int? currentPillIndex = _getPillIndex(widget.currentIndex);
    if (currentPillIndex != null) {
      _lastPillIndex = currentPillIndex;
    }
    final int targetSlotIndex = currentPillIndex ?? _lastPillIndex;
    final bool isPillIndicatorVisible = currentPillIndex != null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.showBackground)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedSlide(
                duration: motionDuration,
                curve: Curves.easeInOutCubic,
                offset: Offset(0, widget.isHidden ? 1 : 0),
                child: AnimatedOpacity(
                  duration: motionDuration,
                  curve: Curves.easeInOutCubic,
                  opacity: widget.isHidden ? 0 : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,

                        colors: [
                          Colors.white.withValues(alpha: .02),
                          Color(0xF2FFFFFF),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        SafeArea(
          top: false,
          left: false,
          right: false,
          bottom: true,
          minimum: EdgeInsets.only(bottom: isIOS ? 0 : 10, top: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Floating Cart Summary Bar
              if (widget.cartItemCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: IgnorePointer(
                    ignoring: widget.isHidden,
                    child: AnimatedSlide(
                      duration: motionDuration,
                      curve: Curves.easeInOutCubic,
                      offset: Offset(0, widget.isHidden ? 1.4 : 0),
                      child: AnimatedScale(
                        duration: motionDuration,
                        curve: Curves.easeInOutCubic,
                        scale: widget.isHidden ? 0.7 : 1.0,
                        alignment: Alignment.bottomCenter,
                        child: AnimatedOpacity(
                          duration: motionDuration,
                          curve: Curves.easeInOutCubic,
                          opacity: widget.isHidden ? 0 : 1,
                          child: _buildCartSummaryBar(),
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox.shrink(key: ValueKey('cart-summary-hidden')),

              // 2. Floating navigation pill & Optional Right-side Product Screen Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16)
                    .copyWith(bottom: isIOS ? 0 : 10),
                child: Center(
                  child: Builder(
                    builder: (context) {
                      final int slotCount = widget.isVideosEnabled ? 4 : 3;
                      const double maxTabWidth = 62.0;
                      final double maxPillWidth =
                          (slotCount * maxTabWidth) + 8.0;

                      if (widget.isShopEnabled) {
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxPillWidth,
                              ),
                              child: _buildPill(
                                barHeight: barHeight,
                                motionDuration: motionDuration,
                                targetSlotIndex: targetSlotIndex,
                                isPillIndicatorVisible: isPillIndicatorVisible,
                                maxTabWidth: maxTabWidth,
                              ),
                            ),
                            const SizedBox(width: 12),
                            _buildShopActionButton(
                              barHeight: barHeight,
                              motionDuration: motionDuration,
                            ),
                          ],
                        );
                      }

                      return ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxPillWidth),
                        child: _buildPill(
                          barHeight: barHeight,
                          motionDuration: motionDuration,
                          targetSlotIndex: targetSlotIndex,
                          isPillIndicatorVisible: isPillIndicatorVisible,
                          maxTabWidth: maxTabWidth,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPill({
    required double barHeight,
    required Duration motionDuration,
    required int targetSlotIndex,
    required bool isPillIndicatorVisible,
    double maxTabWidth = 65.0,
  }) {
    final int slotCount = widget.isVideosEnabled ? 4 : 3;
    final double maxPillWidth = (slotCount * maxTabWidth) + 8.0;

    return IgnorePointer(
      ignoring: widget.isHidden,
      child: AnimatedSlide(
        duration: motionDuration,
        curve: Curves.easeInOutCubic,
        offset: Offset(0, widget.isHidden ? 1.5 : 0),
        child: AnimatedScale(
          duration: motionDuration,
          curve: Curves.easeInOutCubic,
          scale: widget.isHidden ? 0.5 : 1.0,
          alignment: Alignment.bottomCenter,
          child: AnimatedOpacity(
            duration: motionDuration,
            curve: Curves.easeInOutCubic,
            opacity: widget.isHidden ? 0 : 1,
            child: Container(
              width: maxPillWidth,
              constraints: BoxConstraints(maxWidth: maxPillWidth),
              height: barHeight,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 2,
                    offset: const Offset(0, 0),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double slotWidth = (constraints.maxWidth / slotCount)
                      .clamp(0.0, maxTabWidth);
                  final double indicatorLeft =
                      (targetSlotIndex * slotWidth) + 2;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Fluid Sliding Capsule Indicator
                      AnimatedPositioned(
                        duration: motionDuration,
                        curve: Curves.easeOutCubic,
                        left: indicatorLeft,
                        top: 2,
                        bottom: 2,
                        width: slotWidth - 4,
                        child: AnimatedOpacity(
                          duration: motionDuration,
                          opacity: isPillIndicatorVisible ? 1.0 : 0.0,
                          curve: Curves.easeOutCubic,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F3F5),
                              borderRadius: BorderRadius.circular(25),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.025),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Tab Items Row
                      Positioned.fill(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildTabItem(
                              index: 0,
                              icon: LucideIcons.home,
                              label: 'Home',
                              motionDuration: motionDuration,
                            ),
                            _buildTabItem(
                              index: 1,
                              icon: LucideIcons.listChecks,
                              label: 'Reviews',
                              motionDuration: motionDuration,
                            ),
                            if (widget.isVideosEnabled)
                              _buildTabItem(
                                index: 2,
                                icon: LucideIcons.circlePlay,
                                label: 'Videos',
                                motionDuration: motionDuration,
                              ),
                            _buildTabItem(
                              index: 3,
                              icon: LucideIcons.userRound,
                              label: 'Profile',
                              motionDuration: motionDuration,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCartSummaryBar() {
    final count = widget.cartItemCount;
    final subtotal = widget.cartSubtotal;

    return Semantics(
      button: true,
      label:
          'View cart, $count ${count == 1 ? 'item' : 'items'}${subtotal != null && subtotal > 0 ? ', total ₹$subtotal' : ''}',
      child: Material(
        key: const ValueKey('cart-summary'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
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
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onCartPressed?.call();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primary5,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primary100),
                    ),
                    child: const Icon(
                      LucideIcons.shoppingBag,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subtotal != null && subtotal > 0
                              ? '$count ${count == 1 ? 'item' : 'items'} · ₹$subtotal'
                              : '$count ${count == 1 ? 'item' : 'items'} in cart',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const Text(
                          'Tap to review & checkout',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.secondaryDark,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View Cart',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          LucideIcons.arrowRight,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required IconData icon,
    required String label,
    required Duration motionDuration,
  }) {
    final bool isSelected = widget.currentIndex == index;
    final bool isPressed = _pressedTabIndex == index;

    final Color activeIconColor = AppColors.primary800;
    final Color inactiveIconColor = const Color(0xFF64748B);

    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        selected: isSelected,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTapDown: (_) => setState(() => _pressedTabIndex = index),
            onTapUp: (_) => setState(() => _pressedTabIndex = null),
            onTapCancel: () => setState(() => _pressedTabIndex = null),
            onTap: () => _handleTabTap(index),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: SizedBox.expand(
              child: Center(
                child: AnimatedScale(
                  scale: isPressed ? 0.92 : 1.0,
                  duration: motionDuration,
                  curve: Curves.easeOutCubic,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedScale(
                        scale: isSelected ? 1.0 : 0.9,
                        duration: motionDuration,
                        curve: Curves.easeOutBack,
                        child: Icon(
                          icon,
                          color: isSelected
                              ? activeIconColor
                              : inactiveIconColor,
                          size: 22,
                        ),
                      ),
                      // const SizedBox(height: 3),
                      // AnimatedDefaultTextStyle(
                      //   duration: motionDuration,
                      //   curve: Curves.easeOutCubic,
                      //   textAlign: TextAlign.center,
                      //   style: TextStyle(
                      //     fontFamily: 'Inter',
                      //     fontSize: 8,
                      //     fontWeight: isSelected
                      //         ? FontWeight.w700
                      //         : FontWeight.w500,
                      //     color: isSelected
                      //         ? activeTextColor
                      //         : inactiveTextColor,
                      //     letterSpacing: 0.1,
                      //   ),
                      //   child: Text(label, textAlign: TextAlign.center),
                      // ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShopActionButton({
    required double barHeight,
    required Duration motionDuration,
  }) {
    return IgnorePointer(
      ignoring: widget.isHidden,
      child: AnimatedSlide(
        duration: motionDuration,
        curve: Curves.easeInOutCubic,
        offset: Offset(widget.isHidden ? 2.2 : 0, 0),
        child: AnimatedScale(
          duration: motionDuration,
          curve: Curves.easeInOutCubic,
          scale: widget.isHidden ? 0.1 : 1.0,
          alignment: Alignment.centerRight,
          child: AnimatedOpacity(
            duration: motionDuration,
            curve: Curves.easeInOutCubic,
            opacity: widget.isHidden ? 0 : 1,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onShopPressed?.call();
                },
                borderRadius: BorderRadius.circular(36),
                child: Tooltip(
                  message: 'Medicines & Products',
                  child: Container(
                    width: barHeight,
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF1F5F9),
                        width: 1.2,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        LucideIcons.pill,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
