import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/models/care_models.dart';
import '../../domain/models/order_tracking_progress.dart';

class OrderProgressStepper extends StatelessWidget {
  final CareOrder order;
  final CareOrderTracking? tracking;

  const OrderProgressStepper({
    super.key,
    required this.order,
    required this.tracking,
  });

  @override
  Widget build(BuildContext context) {
    final progress = resolveOrderTrackingProgress(order, tracking);
    if (progress.isCancelled) {
      return Semantics(
        label: 'Order delivery cancelled',
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Row(
            children: [
              const Icon(
                LucideIcons.circleX,
                color: AppColors.danger,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  order.status == 'Refunded'
                      ? 'Order refunded'
                      : 'Order cancelled',
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label:
          'Order tracking progress: ${orderTrackingSteps[progress.currentIndex]}',
      child: Column(
        children: List.generate(orderTrackingSteps.length, (index) {
          final isComplete = index < progress.currentIndex;
          final isCurrent = index == progress.currentIndex;
          final color = isComplete || isCurrent
              ? AppColors.primary
              : AppColors.neutral300;
          final label = orderTrackingSteps[index];

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isComplete || isCurrent
                            ? AppColors.primary
                            : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 1.6),
                      ),
                      child: Icon(
                        isComplete ? LucideIcons.check : LucideIcons.circle,
                        size: isComplete ? 13 : 8,
                        color: isComplete || isCurrent
                            ? Colors.white
                            : AppColors.neutral400,
                      ),
                    ),
                    if (index < orderTrackingSteps.length - 1)
                      Container(
                        width: 2,
                        height: 24,
                        color: index < progress.currentIndex
                            ? AppColors.primary
                            : AppColors.neutral200,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: isCurrent
                              ? AppColors.primaryDark
                              : AppColors.secondaryDark,
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      if (isCurrent &&
                          progress.carrierStatus.isNotEmpty &&
                          progress.carrierStatus.trim().toLowerCase() !=
                              label.trim().toLowerCase())
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            progress.carrierStatus,
                            style: const TextStyle(
                              color: AppColors.neutral500,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
