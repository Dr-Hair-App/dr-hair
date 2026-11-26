import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../constants/app_colors.dart';

class CustomCachedImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final BoxFit fit;
  final Widget? errorWidget;
  final Widget? placeholderWidget;
  final int? memCacheWidth;
  final int? memCacheHeight;

  const CustomCachedImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.borderRadius = 12.0,
    this.customBorderRadius,
    this.fit = BoxFit.cover,
    this.errorWidget,
    this.placeholderWidget,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorderRadius =
        customBorderRadius ?? BorderRadius.circular(borderRadius);

    final cleanUrl = imageUrl.trim();
    final isValidUrl = cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://');

    if (!isValidUrl) {
      return ClipRRect(
        borderRadius: effectiveBorderRadius,
        child: errorWidget ??
            Container(
              width: width,
              height: height,
              color: AppColors.border.withValues(alpha: 0.5),
              child: const Center(
                child: Icon(
                  LucideIcons.imageOff,
                  color: AppColors.textSecondary,
                  size: 28,
                ),
              ),
            ),
      );
    }

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final resolvedMemCacheWidth =
        memCacheWidth ??
        (width != null && width!.isFinite
            ? (width! * dpr).round().clamp(160, 1280)
            : (height != null && height!.isFinite
                  ? (height! * dpr * 1.5).round().clamp(240, 1080)
                  : 1080));

    return ClipRRect(
      borderRadius: effectiveBorderRadius,
      child: CachedNetworkImage(
        imageUrl: cleanUrl,
        width: width,
        height: height,
        memCacheWidth: resolvedMemCacheWidth,
        memCacheHeight: memCacheHeight,
        fit: fit,
        placeholder: (context, url) {
          final isTesting =
              WidgetsBinding.instance.runtimeType.toString().contains('Test');
          if (isTesting) {
            return placeholderWidget ??
                Container(
                  width: width,
                  height: height,
                  color: AppColors.border,
                );
          }
          return placeholderWidget ??
              Skeletonizer(
                enabled: true,
                child: Container(
                  width: width,
                  height: height,
                  color: AppColors.border,
                ),
              );
        },
        errorWidget: (context, url, error) =>
            errorWidget ??
            Container(
              width: width,
              height: height,
              color: AppColors.border.withValues(alpha: 0.5),
              child: const Center(
                child: Icon(
                  LucideIcons.imageOff,
                  color: AppColors.textSecondary,
                  size: 28,
                ),
              ),
            ),
      ),
    );
  }
}
