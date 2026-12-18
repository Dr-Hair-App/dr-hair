import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import 'app_button.dart';
import 'apple_bottom_sheet.dart';

enum PaymentResultType { success, failed, pending }

/// Displays a polished bottom sheet for payment, booking, or cancellation results.
///
/// Returns `true` if the user taps the primary action button, or `null`/`false`
/// when dismissed.
Future<bool?> showPaymentResultSheet(
  BuildContext context, {
  required PaymentResultType type,
  String? title,
  String? message,
  String? actionLabel,
  String? secondaryLabel,
  String? reference,
  bool isDismissible = true,
}) {
  return showAppleBottomSheet<bool>(
    context,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    builder: (sheetContext) => PaymentResultSheetContent(
      type: type,
      title: title,
      message: message,
      actionLabel: actionLabel,
      secondaryLabel: secondaryLabel,
      reference: reference,
    ),
  );
}

class PaymentResultSheetContent extends StatelessWidget {
  const PaymentResultSheetContent({
    super.key,
    required this.type,
    this.title,
    this.message,
    this.actionLabel,
    this.secondaryLabel,
    this.reference,
  });

  final PaymentResultType type;
  final String? title;
  final String? message;
  final String? actionLabel;
  final String? secondaryLabel;
  final String? reference;

  ({
    String title,
    String message,
    String actionLabel,
    String asset,
    IconData icon,
    Color tint,
    Color bg,
  })
  _defaults() => switch (type) {
    PaymentResultType.success => (
      title: 'Confirmed',
      message: 'Your payment and request have been confirmed.',
      actionLabel: 'Done',
      asset: 'assets/animations/payment/success.json',
      icon: LucideIcons.checkCircle2,
      tint: AppColors.success,
      bg: const Color(0xFFECFDF5),
    ),
    PaymentResultType.failed => (
      title: 'Payment unsuccessful',
      message: 'Your payment was not completed. You can retry or try another option.',
      actionLabel: 'Retry',
      asset: 'assets/animations/payment/failed.json',
      icon: LucideIcons.alertCircle,
      tint: AppColors.danger,
      bg: const Color(0xFFFEF2F2),
    ),
    PaymentResultType.pending => (
      title: 'Awaiting confirmation',
      message: 'We have not confirmed your payment yet. Check the status before paying again.',
      actionLabel: 'Check status',
      asset: 'assets/animations/payment/pending.json',
      icon: LucideIcons.clock3,
      tint: const Color(0xFFD97706),
      bg: const Color(0xFFFFFBEB),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final defaults = _defaults();
    final resolvedTitle = title ?? defaults.title;
    final resolvedMessage = message ?? defaults.message;
    final resolvedAction = actionLabel ?? defaults.actionLabel;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 96,
                height: 96,
                child: disableAnimations
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: _FallbackBadge(
                          icon: defaults.icon,
                          tint: defaults.tint,
                          bg: defaults.bg,
                        ),
                      )
                    : Lottie.asset(
                        defaults.asset,
                        width: 96,
                        height: 96,
                        fit: BoxFit.contain,
                        alignment: Alignment.center,
                        animate: true,
                        repeat: type == PaymentResultType.pending,
                        errorBuilder: (_, _, _) => Padding(
                          padding: const EdgeInsets.all(12),
                          child: _FallbackBadge(
                            icon: defaults.icon,
                            tint: defaults.tint,
                            bg: defaults.bg,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              Text(
                resolvedTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                resolvedMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
              if (reference != null && reference!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Ref: ${reference!.trim()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              AppButton(
                height: 48,
                text: resolvedAction,
                variant: AppButtonVariant.filled,
                backgroundColor: type == PaymentResultType.failed
                    ? AppColors.primary
                    : AppColors.secondary,
                foregroundColor: Colors.white,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(
                      secondaryLabel!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackBadge extends StatelessWidget {
  const _FallbackBadge({
    required this.icon,
    required this.tint,
    required this.bg,
  });

  final IconData icon;
  final Color tint;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(icon, size: 42, color: tint),
    );
  }
}
