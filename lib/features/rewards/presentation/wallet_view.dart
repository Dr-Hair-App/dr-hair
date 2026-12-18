import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/utils/sdui_overlay_event_bus.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/apple_bottom_sheet.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/payment_result_sheet.dart';
import '../data/rewards_api.dart';
import 'rewards_cubit.dart';
import 'widgets/rewards_animations.dart';
import 'widgets/rewards_components.dart';
import 'widgets/wallet_components.dart';

class WalletView extends StatefulWidget {
  const WalletView({super.key});

  @override
  State<WalletView> createState() => _WalletViewState();
}

class _WalletViewState extends State<WalletView> {
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  WalletSnapshot? _wallet;
  List<Map<String, dynamic>> _ledger = [];
  bool _walletBusy = false;
  String? _walletError;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  Future<void> _loadWallet({bool more = false}) async {
    if (_walletBusy) return;
    final offset = more ? _wallet?.nextOffset : 0;
    if (offset == null) return;
    final api = context.read<RewardsCubit>().api;
    setState(() {
      _walletBusy = true;
      _walletError = null;
    });
    try {
      final next = await api.wallet(offset: offset);
      if (!mounted) return;
      setState(() {
        _wallet = next;
        _ledger = [if (more) ..._ledger, ...next.activity];
      });
    } catch (_) {
      if (mounted) {
        setState(() => _walletError = 'Could not load wallet activity.');
      }
    } finally {
      if (mounted) setState(() => _walletBusy = false);
    }
  }

  Future<void> _checkTopup(String id) async {
    if (_walletBusy) return;
    final api = context.read<RewardsCubit>().api;
    setState(() => _walletBusy = true);
    String? resultStatus;
    var hadError = false;
    try {
      resultStatus = await api.reconcileTopup(id);
    } catch (_) {
      hadError = true;
    } finally {
      if (mounted) {
        setState(() => _walletBusy = false);
        await _loadWallet();
      }
    }
    if (!mounted) return;
    if (hadError) {
      final retry = await showPaymentResultSheet(
        context,
        type: PaymentResultType.failed,
        title: 'Could not confirm top-up',
        message: 'We could not verify this payment right now. Try again.',
        actionLabel: 'Retry check',
        secondaryLabel: 'Close',
      );
      if (retry == true && mounted) await _checkTopup(id);
      return;
    }
    if (resultStatus == 'credited') {
      SduiOverlayEventBus.emit('wallet.topped_up');
      await showPaymentResultSheet(
        context,
        type: PaymentResultType.success,
        title: 'Wallet topped up',
        message: 'Your wallet balance was updated and is ready to use.',
        actionLabel: 'Done',
      );
    } else if (resultStatus == 'expired') {
      final addAgain = await showPaymentResultSheet(
        context,
        type: PaymentResultType.failed,
        title: 'Top-up expired',
        message: 'This top-up expired. You can add money again.',
        actionLabel: 'Add money',
        secondaryLabel: 'Close',
      );
      if (addAgain == true && mounted) {
        final cubit = context.read<RewardsCubit>();
        final res = await showAddMoneyBottomSheet(context, _wallet, cubit.api);
        if (!mounted) return;
        await _loadWallet();
        if (res == 'credited' && mounted) {
          SduiOverlayEventBus.emit('wallet.topped_up');
          await showPaymentResultSheet(
            context,
            type: PaymentResultType.success,
            title: 'Wallet topped up',
            message: 'Your wallet balance was updated and is ready to use.',
            actionLabel: 'Done',
          );
        }
      }
    } else {
      final recheck = await showPaymentResultSheet(
        context,
        type: PaymentResultType.pending,
        title: 'Top-up awaiting confirmation',
        message: 'Cashfree has not confirmed this payment yet. Check again in a moment.',
        actionLabel: 'Check status',
        secondaryLabel: 'Close',
      );
      if (recheck == true && mounted) await _checkTopup(id);
    }
  }

  String _entryTitle(Map<String, dynamic> entry) => switch (entry['kind']) {
    'topup' => 'Cashfree top-up',
    'purchase' => 'Product order',
    'booking' => 'Clinic booking',
    'topup_refund' => 'Top-up refund',
    _ => 'Wallet reversal',
  };

  Future<void> _showEntry(Map<String, dynamic> entry) =>
      showAppleBottomSheet<void>(
        context,
        builder: (sheetContext) {
          final visual = _entryVisual(entry);
          final amount = (entry['amount_paise'] as num?)?.toInt() ?? 0;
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
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: visual.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(visual.icon, color: visual.color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _entryTitle(entry),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              Text(
                                visual.subtitle,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${amount >= 0 ? '+' : '-'}${walletAmount(amount.abs())}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: amount >= 0
                                ? AppColors.secondary
                                : AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Date: ${entry['created_at']} UTC',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            'Reference: ${entry['reference']}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

  ({IconData icon, Color color, String subtitle}) _entryVisual(
    Map<String, dynamic> entry,
  ) {
    final kind = (entry['kind'] as String? ?? '').toLowerCase();
    final ref = (entry['reference'] as String? ?? '').toLowerCase();
    final combined = '$kind $ref';
    final amount = (entry['amount_paise'] as num?)?.toInt() ?? 0;

    if (combined.contains('refund')) {
      return (
        icon: LucideIcons.rotateCcw,
        color: const Color(0xFF2563EB),
        subtitle: 'Refund credited',
      );
    }
    if (combined.contains('cancel')) {
      return (
        icon: LucideIcons.circleX,
        color: const Color(0xFFD97706),
        subtitle: 'Cancelled & reversed',
      );
    }
    if (combined.contains('topup') ||
        combined.contains('bank') ||
        combined.contains('add')) {
      return (
        icon: LucideIcons.landmark,
        color: AppColors.secondary,
        subtitle: 'Added from bank / UPI',
      );
    }
    if (combined.contains('consult') || combined.contains('appointment')) {
      return (
        icon: LucideIcons.stethoscope,
        color: const Color(0xFF4F46E5),
        subtitle: 'Doctor consultation',
      );
    }
    if (combined.contains('gift') ||
        combined.contains('reward') ||
        combined.contains('referral')) {
      return (
        icon: LucideIcons.gift,
        color: AppColors.secondary,
        subtitle: 'Gift reward',
      );
    }
    if (amount < 0 ||
        combined.contains('kit') ||
        combined.contains('order') ||
        combined.contains('checkout')) {
      return (
        icon: LucideIcons.shoppingBag,
        color: AppColors.primary,
        subtitle: 'Kit & product order',
      );
    }
    return (
      icon: LucideIcons.arrowDownLeft,
      color: AppColors.secondary,
      subtitle: 'Credited to wallet',
    );
  }

  Widget _walletActivity({String direction = 'all'}) {
    final wallet = _wallet;
    final filteredLedger = _ledger.where((entry) {
      final amount = (entry['amount_paise'] as num?)?.toInt() ?? 0;
      if (direction == 'credit') return amount > 0;
      if (direction == 'debit') return amount < 0;
      return true;
    }).toList();
    final pendingList = direction == 'debit'
        ? const <Map<String, dynamic>>[]
        : (wallet?.pending ?? const <Map<String, dynamic>>[]);

    final rows = <Widget>[
      for (final pending in pendingList)
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _walletBusy
              ? null
              : () => _checkTopup(pending['id'] as String),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    LucideIcons.clock3,
                    color: Color(0xFFD97706),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pending top-up · ${walletAmount(pending['amount_paise'] as int)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Tap to verify bank / UPI status',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _walletBusy
                      ? null
                      : () => _checkTopup(pending['id'] as String),
                  child: const Text('Check'),
                ),
              ],
            ),
          ),
        ),
      for (final entry in filteredLedger)
        Builder(
          builder: (context) {
            final amount = (entry['amount_paise'] as num?)?.toInt() ?? 0;
            final visual = _entryVisual(entry);
            final date = (entry['created_at'] as String? ?? '')
                .split(' ')
                .first;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _showEntry(entry),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    Icon(visual.icon, color: visual.color, size: 19),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _entryTitle(entry),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),

                          Text(
                            date.isEmpty
                                ? visual.subtitle
                                : '${visual.subtitle} · $date',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${amount < 0 ? '−' : '+'}${walletAmount(amount.abs())}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: amount < 0
                            ? AppColors.primary
                            : AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
    ];

    return RewardsSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  direction == 'credit'
                      ? 'Money Added & Refunds'
                      : direction == 'debit'
                      ? 'Money Used (Kits & Consults)'
                      : 'Wallet Transactions',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          if (_walletBusy)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (_walletError case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(error),
                  trailing: TextButton(
                    onPressed: _loadWallet,
                    child: const Text('Retry'),
                  ),
                ),
              ),
            ),
          if (wallet != null && wallet.enabled && rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                direction == 'credit'
                    ? 'No money added or refunded yet.'
                    : direction == 'debit'
                    ? 'No kit or consultation payments yet.'
                    : 'No wallet transactions yet.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          if (rows.isNotEmpty) const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1)
              const DottedDivider(
                height: 12,
                dotWidth: 4,
                dotHeight: 1,
                spacing: 2,
                borderRadius: 0,
              ),
          ],
          if (wallet?.nextOffset != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextButton(
                onPressed: _walletBusy ? null : () => _loadWallet(more: true),
                child: const Text('Load more payments'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    AppToast.showSuccess(context, 'Code copied');
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RewardsCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        title: const Text(
          'Wallet',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Orders',
            onPressed: () => context.push(RouteNames.orders),
            icon: const Icon(
              LucideIcons.receiptText,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: BlocBuilder<RewardsCubit, RewardsState>(
        builder: (context, state) {
          final data = state.summary;
          Future<void> refreshAll() async {
            await Future.wait([cubit.refresh(), _loadWallet()]);
          }

          return DefaultTabController(
            length: 4,
            child: NestedScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (state.busy && data != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: const LinearProgressIndicator(
                                    minHeight: 3,
                                    color: AppColors.secondary,
                                    backgroundColor: AppColors.border,
                                  ),
                                ),
                              ),
                            if (state.error case final message?)
                              RewardsErrorBanner(message: message),
                            if (state.busy && data == null)
                              const RewardsWalletSkeleton(),
                            if (data == null && !state.busy)
                              RewardsEmptyRetryCard(onRetry: cubit.refresh),
                            if (data != null)
                              ..._walletContent(data, state, cubit),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SliverOverlapAbsorber(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                  sliver: SliverPersistentHeader(
                    pinned: true,
                    delegate: _WalletHistoryTabsDelegate(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Material(
                            color: AppColors.background,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: _CupertinoPillTabBar(
                                tabs: ['All', 'Credit', 'Debit', 'Gifts'],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              body: Builder(
                builder: (innerContext) {
                  final overlapHandle =
                      NestedScrollView.sliverOverlapAbsorberHandleFor(
                        innerContext,
                      );
                  return TabBarView(
                    children: [
                      _historyTab(
                        state: state,
                        data: data,
                        direction: 'all',
                        showGifts: true,
                        showPayments: true,
                        overlapHandle: overlapHandle,
                        onRefresh: refreshAll,
                        cubit: cubit,
                      ),
                      _historyTab(
                        state: state,
                        data: data,
                        direction: 'credit',
                        showPayments: true,
                        overlapHandle: overlapHandle,
                        onRefresh: refreshAll,
                        cubit: cubit,
                      ),
                      _historyTab(
                        state: state,
                        data: data,
                        direction: 'debit',
                        showPayments: true,
                        overlapHandle: overlapHandle,
                        onRefresh: refreshAll,
                        cubit: cubit,
                      ),
                      _historyTab(
                        state: state,
                        data: data,
                        showGifts: true,
                        overlapHandle: overlapHandle,
                        onRefresh: refreshAll,
                        cubit: cubit,
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _historyTab({
    required RewardsState state,
    required RewardsSummary? data,
    String direction = 'all',
    bool showGifts = false,
    bool showPayments = false,
    required SliverOverlapAbsorberHandle overlapHandle,
    required Future<void> Function() onRefresh,
    required RewardsCubit cubit,
  }) => RefreshIndicator(
    color: AppColors.secondary,
    onRefresh: onRefresh,
    child: CustomScrollView(
      key: PageStorageKey('wallet-history-$direction-$showGifts-$showPayments'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverOverlapInjector(handle: overlapHandle),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showPayments) _walletActivity(direction: direction),
                    if (showPayments && showGifts) const SizedBox(height: 14),
                    if (showGifts)
                      RewardsEntrance(
                        delay: const Duration(milliseconds: 90),
                        offsetY: 14,
                        child: WalletHistorySection(
                          activity: state.activity,
                          hasMore: data?.nextActivityOffset != null,
                          busy: state.busy,
                          onCopyCode: _copy,
                          onUseGiftInCart: (code) => context
                              .push(RouteNames.cart, extra: (giftCode: code))
                              .then((_) {
                                if (mounted) cubit.refresh();
                              }),
                          onLoadMoreGifts: cubit.more,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _walletContent(
    RewardsSummary data,
    RewardsState state,
    RewardsCubit cubit,
  ) {
    final availableGiftsCount =
        data.availableGifts ??
        state.activity.where((e) => e.status == 'available').length;

    return [
      RewardsEntrance(
        offsetY: 18,
        child: WalletHeroBalanceCard(
          data: data,
          availableGiftsCount: availableGiftsCount,
          wallet: _wallet,
          onAddMoney: () async {
            final res = await showAddMoneyBottomSheet(context, _wallet, cubit.api);
            if (!mounted) return;
            await _loadWallet();
            if (res == 'credited' && mounted) {
              SduiOverlayEventBus.emit('wallet.topped_up');
              await showPaymentResultSheet(
                context,
                type: PaymentResultType.success,
                title: 'Wallet topped up',
                message: 'Your wallet balance was updated and is ready to use.',
                actionLabel: 'Done',
              );
            }
          },
          onReferAndEarn: () =>
              context.push(RouteNames.referralRewards).then((_) {
                if (mounted) cubit.refresh();
              }),
        ),
      ),
      const SizedBox(height: 14),
      RewardsEntrance(
        delay: const Duration(milliseconds: 60),
        offsetY: 16,
        child: WalletSummaryStrip(
          activeGiftsCount: availableGiftsCount,
          giftValue: data.balance,
          totalReferrals: data.total,
        ),
      ),
      const SizedBox(height: 14),
      RewardsEntrance(
        delay: const Duration(milliseconds: 110),
        offsetY: 18,
        child: WalletQuickActionsGrid(
          onShop: () => context.push(RouteNames.products),
          onBookConsult: () => context.push(RouteNames.clinicAppointment),
          onOrders: () => context.push(RouteNames.orders),
        ),
      ),
      if (!data.applied && data.enabled) ...[
        const SizedBox(height: 16),
        RewardsEntrance(
          delay: const Duration(milliseconds: 140),
          offsetY: 16,
          child: RewardsSurfaceCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    LucideIcons.ticket,
                    size: 18,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Have a referral code?',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Get ₹${data.inviteeReward} off a qualifying first order',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    minimumSize: const Size(64, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: state.busy
                      ? null
                      : () => showApplyReferralBottomSheet(
                          context,
                          cubit,
                          controller: _code,
                          formKey: _form,
                        ),
                  child: const Text(
                    'Apply',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
  }
}

class _CupertinoPillTabBar extends StatelessWidget {
  const _CupertinoPillTabBar({required this.tabs});

  final List<String> tabs;

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final animation = controller.animation!;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EEF5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final value = animation.value.clamp(
            0.0,
            (tabs.length - 1).toDouble(),
          );
          final alignmentX = tabs.length <= 1
              ? 0.0
              : -1.0 + (value / (tabs.length - 1)) * 2.0;

          return Stack(
            children: [
              Align(
                alignment: Alignment(alignmentX, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / tabs.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => controller.animateTo(
                          i,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                        ),
                        child: Center(
                          child: Text(
                            tabs[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: (value - i).abs() < 0.5
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: (value - i).abs() < 0.5
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WalletHistoryTabsDelegate extends SliverPersistentHeaderDelegate {
  _WalletHistoryTabsDelegate({required this.child});

  final Widget child;

  @override
  double get minExtent => 60;

  @override
  double get maxExtent => 60;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;

  @override
  bool shouldRebuild(covariant _WalletHistoryTabsDelegate oldDelegate) =>
      oldDelegate.child != child;
}
