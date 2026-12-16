import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../../../../core/payment/cashfree_payment_service.dart';
import '../../data/rewards_api.dart';
import 'rewards_components.dart';

class WalletHeroBalanceCard extends StatelessWidget {
  const WalletHeroBalanceCard({
    super.key,
    required this.data,
    required this.availableGiftsCount,
    this.wallet,
    required this.onAddMoney,
    required this.onReferAndEarn,
  });

  final RewardsSummary data;
  final WalletSnapshot? wallet;
  final int availableGiftsCount;
  final VoidCallback onAddMoney;
  final VoidCallback onReferAndEarn;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F2342), Color(0xFF1A365D), Color(0xFF115E59)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F2342),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
        child: Stack(
          children: [
            Positioned(
              top: -42,
              right: -32,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2DD4BF).withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              bottom: -54,
              left: -36,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    wallet?.enabled == true
                        ? walletAmount(wallet!.balance)
                        : '₹${data.balance}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1.2,
                      height: 1.0,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    wallet?.enabled == true
                        ? 'Wallet balance · Sandbox funds'
                        : 'Available referral gifts',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.68),
                      letterSpacing: 0.1,
                    ),
                  ),
                  if (availableGiftsCount > 0 ||
                      data.freeConsultationUnlocked) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2DD4BF).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF85DED1).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        data.freeConsultationUnlocked
                            ? 'Free Consult Unlocked'
                            : '$availableGiftsCount Active Gift${availableGiftsCount > 1 ? 's' : ''}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF9CE6DC),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            minimumSize: const Size.fromHeight(46),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: onAddMoney,
                          child: const Text(
                            'Add Money',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.14,
                            ),
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(46),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          onPressed: onReferAndEarn,
                          child: const Text(
                            'Refer & Earn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WalletSummaryStrip extends StatelessWidget {
  const WalletSummaryStrip({
    super.key,
    required this.activeGiftsCount,
    required this.giftValue,
    required this.totalReferrals,
  });

  final int activeGiftsCount;
  final int giftValue;
  final int totalReferrals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x071A365D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _metricCell(
              label: 'Active Gifts',
              value: '$activeGiftsCount',
              accent: AppColors.secondary,
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.border,
            ),
            _metricCell(
              label: 'Gift value',
              value: '₹$giftValue',
              accent: AppColors.primary,
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.border,
            ),
            _metricCell(
              label: 'Referrals',
              value: '$totalReferrals',
              accent: const Color(0xFF2563EB),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _metricCell({
    required String label,
    required String value,
    required Color accent,
  }) => Expanded(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: accent,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}

class WalletQuickActionsGrid extends StatelessWidget {
  const WalletQuickActionsGrid({
    super.key,
    required this.onShop,
    required this.onBookConsult,
    required this.onOrders,
  });

  final VoidCallback onShop;
  final VoidCallback onBookConsult;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final actions = [
      (
        icon: LucideIcons.shoppingBag,
        label: 'Shop Kits',
        color: AppColors.secondary,
        onTap: onShop,
      ),
      (
        icon: LucideIcons.stethoscope,
        label: 'Consult',
        color: const Color(0xFF2563EB),
        onTap: onBookConsult,
      ),
      (
        icon: LucideIcons.packageCheck,
        label: 'Orders',
        color: const Color(0xFFD97706),
        onTap: onOrders,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < actions.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < actions.length - 1 ? 10 : 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: actions[i].onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: actions[i].color.withValues(alpha: 0.11),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          actions[i].icon,
                          size: 17,
                          color: actions[i].color,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        actions[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class WalletHistorySection extends StatelessWidget {
  const WalletHistorySection({
    super.key,
    required this.activity,
    required this.hasMore,
    required this.busy,
    required this.onCopyCode,
    required this.onUseGiftInCart,
    required this.onLoadMoreGifts,
  });

  final List<RewardActivity> activity;
  final bool hasMore;
  final bool busy;
  final ValueChanged<String> onCopyCode;
  final ValueChanged<String> onUseGiftInCart;
  final VoidCallback onLoadMoreGifts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Referral gifts', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      if (activity.isEmpty)
        const RewardsSurfaceCard(
          child: Text('Your referral gifts will appear here.'),
        ),
      for (final gift in activity) ...[
        _GiftActivityCard(
          entry: gift,
          onCopyCode: onCopyCode,
          onUseGiftInCart: onUseGiftInCart,
        ),
        const SizedBox(height: 12),
      ],
      if (hasMore)
        OutlinedButton(
          onPressed: busy ? null : onLoadMoreGifts,
          child: const Text('Load more gift activity'),
        ),
    ],
  );
}

class _GiftActivityCard extends StatelessWidget {
  const _GiftActivityCard({
    required this.entry,
    required this.onCopyCode,
    required this.onUseGiftInCart,
  });

  final RewardActivity entry;
  final ValueChanged<String> onCopyCode;
  final ValueChanged<String> onUseGiftInCart;

  @override
  Widget build(BuildContext context) {
    final isAvailable = entry.status == 'available';
    final isUsed = entry.status == 'used';
    final accent = isAvailable
        ? AppColors.secondary
        : isUsed
        ? AppColors.textSecondary
        : const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x081A365D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(LucideIcons.gift, size: 19, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '₹${entry.amount} Gift Reward',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switch (entry.status) {
                        'available' =>
                          'Ready to use on orders of ₹${entry.minimum}+',
                        'used' => 'Applied to an order',
                        _ => 'Unlocks after qualifying order delivery',
                      },
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entry.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          if (entry.code case final code?) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      code,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy code',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onCopyCode(code),
                    icon: const Icon(
                      LucideIcons.copy,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => onUseGiftInCart(code),
                    child: const Text(
                      'Use',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens the wallet top-up sheet from the existing wallet entry point.
Future<void> showAddMoneyBottomSheet(
  BuildContext context,
  WalletSnapshot? wallet,
  RewardsApi api,
) {
  return showAppleBottomSheet<void>(
    context,
    builder: (_) => _AddMoneySheetContent(wallet: wallet, api: api),
  );
}

class _AddMoneySheetContent extends StatefulWidget {
  const _AddMoneySheetContent({required this.wallet, required this.api});

  final WalletSnapshot? wallet;
  final RewardsApi api;

  @override
  State<_AddMoneySheetContent> createState() => _AddMoneySheetContentState();
}

class _AddMoneySheetContentState extends State<_AddMoneySheetContent> {
  late final _amount = TextEditingController(
    text: ((widget.wallet?.presets.firstOrNull ?? 0) ~/ 100).toString(),
  );
  bool _busy = false;
  int? _requestedAmount;
  String? _key;
  String? _message;
  String? _orderId;

  Future<void> _pay(int paise) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (_requestedAmount != paise || _key == null) {
      _requestedAmount = paise;
      _key = 'topup_${DateTime.now().microsecondsSinceEpoch}';
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await widget.api.startTopup(paise, _key!);
      if (!mounted) return;
      _orderId = data['id'] as String;
      final session = CashfreePaymentSession.fromJson(
        data['session'] as Map<String, dynamic>,
      );
      if (session.environment != CashfreeEnvironment.sandbox) {
        throw StateError('Unexpected payment environment');
      }
      final payment = await CashfreePaymentService.instance
          .launchPaymentSession(context: context, session: session);
      final status = await widget.api.reconcileTopup(_orderId!);
      if (!mounted) return;
      if (status == 'credited') {
        Navigator.of(context).pop();
        return;
      }
      if (status == 'expired') {
        _key = null;
        _orderId = null;
      }
      setState(
        () => _message = switch (status) {
          'expired' => 'Payment session expired. Start a new top-up.',
          _ when payment.isCancelled => 'Payment cancelled. You can retry.',
          _ when payment.isFailed => 'Payment failed. You can retry.',
          _ => 'Payment is awaiting confirmation. Check it in Wallet activity.',
        },
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = _orderId == null
              ? 'Could not open Cashfree. Please try again.'
              : 'Could not confirm payment. Check its status in Wallet activity.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final wallet = widget.wallet;
    final enabled = wallet?.enabled == true;
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Material(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            LucideIcons.walletCards,
                            color: AppColors.secondary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Add money',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: _busy
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(LucideIcons.x),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.info,
                              color: colors.onSecondaryContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                enabled
                                    ? 'Cashfree test mode. Use sandbox funds for product orders and in-clinic bookings.'
                                    : 'Wallet top-ups are currently unavailable.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (wallet != null && wallet.enabled)
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _amount,
                        builder: (context, value, _) {
                          final selectedAmount = int.tryParse(value.text);
                          final valid =
                              selectedAmount != null &&
                              selectedAmount >= wallet.minimum ~/ 100 &&
                              selectedAmount <= wallet.maximum ~/ 100;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: _amount,
                                enabled: !_busy,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Amount',
                                  prefixText: '₹ ',
                                  helperText:
                                      '${walletAmount(wallet.minimum)} to ${walletAmount(wallet.maximum)}',
                                  helperMaxLines: 2,
                                  errorText: value.text.isEmpty || valid
                                      ? null
                                      : 'Enter an amount within the allowed range.',
                                  errorMaxLines: 2,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      RewardsTheme.controlRadius,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  for (final preset in wallet.presets.map(
                                    (paise) => paise ~/ 100,
                                  ))
                                    ChoiceChip(
                                      label: Text('₹$preset'),
                                      selected: selectedAmount == preset,
                                      onSelected: _busy
                                          ? null
                                          : (_) {
                                              final text = '$preset';
                                              _amount.value = TextEditingValue(
                                                text: text,
                                                selection:
                                                    TextSelection.collapsed(
                                                      offset: text.length,
                                                    ),
                                              );
                                            },
                                    ),
                                ],
                              ),
                              if (_message case final message?) ...[
                                const SizedBox(height: 12),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(message),
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: !valid || _busy
                                    ? null
                                    : () => _pay(selectedAmount * 100),
                                child: Text(
                                  _busy
                                      ? 'Checking payment…'
                                      : 'Continue with Cashfree',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    if (!enabled)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
