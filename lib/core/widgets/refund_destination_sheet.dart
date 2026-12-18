import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import 'app_button.dart';
import 'apple_bottom_sheet.dart';

/// Presents a bottom sheet to choose where a Cashfree refund should be sent.
///
/// Returns `'wallet'` or `'original'`, or `null` when dismissed.
Future<String?> showRefundDestinationSheet(
  BuildContext context, {
  String kind = 'booking',
  bool walletEnabled = true,
  String? lockedDestination,
}) {
  return showAppleBottomSheet<String>(
    context,
    builder: (sheetContext) => _RefundDestinationSheetContent(
      kind: kind,
      walletEnabled: walletEnabled,
      lockedDestination: lockedDestination,
    ),
  );
}

class _RefundDestinationSheetContent extends StatefulWidget {
  const _RefundDestinationSheetContent({
    required this.kind,
    required this.walletEnabled,
    required this.lockedDestination,
  });

  final String kind;
  final bool walletEnabled;
  final String? lockedDestination;

  @override
  State<_RefundDestinationSheetContent> createState() =>
      _RefundDestinationSheetContentState();
}

class _RefundDestinationSheetContentState
    extends State<_RefundDestinationSheetContent> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.lockedDestination ?? 'original';
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.lockedDestination != null;
    final canWallet = widget.walletEnabled || widget.lockedDestination == 'wallet';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                locked ? 'Complete refund' : 'Choose refund destination',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Choose where your Cashfree payment for this ${widget.kind} should be refunded.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              _RefundOptionCard(
                icon: LucideIcons.wallet,
                title: 'Dr. Hair wallet',
                subtitle: canWallet
                    ? 'Usually available within 2 minutes.'
                    : 'Currently unavailable for this account.',
                selected: _selected == 'wallet',
                enabled: canWallet && !locked,
                onTap: () => setState(() => _selected = 'wallet'),
              ),
              const SizedBox(height: 10),
              _RefundOptionCard(
                icon: LucideIcons.creditCard,
                title: 'Original payment method',
                subtitle: 'Usually 2–3 business days after processing.',
                selected: _selected == 'original',
                enabled: !locked,
                onTap: () => setState(() => _selected = 'original'),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Go back',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      height: 46,
                      text: locked ? 'Retry refund' : 'Confirm refund',
                      variant: AppButtonVariant.filled,
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.of(context).pop(_selected),
                    ),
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

class _RefundOptionCard extends StatelessWidget {
  const _RefundOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled || selected ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFF8F5) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.secondary : const Color(0xFFE2E8F0),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.secondary : AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 20,
                color: selected ? AppColors.secondary : const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
