import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/apple_bottom_sheet.dart';
import '../data/rewards_api.dart';
import 'rewards_cubit.dart';
import 'widgets/rewards_animations.dart';
import 'widgets/rewards_components.dart';

class RewardsView extends StatefulWidget {
  const RewardsView({super.key});

  @override
  State<RewardsView> createState() => _RewardsViewState();
}

class _RewardsViewState extends State<RewardsView>
    with SingleTickerProviderStateMixin {
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _scrollProgress = ValueNotifier<double>(0);

  late final AnimationController _entranceCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  late final Animation<double> _curtainAnim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.0, 0.56, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _sunburstIntroAnim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.06, 0.72, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _bannerContentAnim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.12, 0.62, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _milestoneAnim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.32, 0.70, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _card1Anim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.42, 0.78, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _card2Anim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.52, 0.88, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _card3Anim = CurvedAnimation(
    parent: _entranceCtrl,
    curve: const Interval(0.62, 1.00, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (context.read<RewardsCubit>().state.summary != null) {
      _entranceCtrl.forward();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final next = (_scrollController.offset / 110.0).clamp(0.0, 1.0);
    if ((next - _scrollProgress.value).abs() > 0.005) {
      _scrollProgress.value = next;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollProgress.dispose();
    _entranceCtrl.dispose();
    _code.dispose();
    super.dispose();
  }

  void _notice(String message) {
    if (mounted) AppToast.show(context, SnackBar(content: Text(message)));
  }

  Future<void> _copy(String code) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
      _notice('Code copied.');
    } catch (_) {
      _notice('Could not copy the code. Select it to copy manually.');
    }
  }

  String _inviteMessage(String code) {
    final data = context.read<RewardsCubit>().state.summary;
    final offer = data == null || data.inviteeReward <= 0
        ? ''
        : ' Get ₹${data.inviteeReward} off an eligible first order.';
    return 'Join me on Dr. Hair! Enter my referral code $code in Profile → Refer & Get Gift before your first order.$offer';
  }

  Future<void> _share(BuildContext buttonContext, String code) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: _inviteMessage(code),
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      _notice('Sharing is unavailable. You can copy your code instead.');
    }
  }

  Future<void> _shareWhatsApp(BuildContext buttonContext, String code) async {
    final text = _inviteMessage(code);
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}
    if (buttonContext.mounted) {
      await _share(buttonContext, code);
    }
  }

  void _openGetGiftSheet({
    required RewardsSummary data,
    RewardActivity? entry,
  }) {
    showAppleBottomSheet<void>(
      context,
      builder: (sheetContext) => _GetGiftBottomSheet(
        data: data,
        entry: entry,
        onCopy: _copy,
        onShare: (btnCtx, code) => _share(btnCtx, code),
        onUseInCart: (giftCode) {
          Navigator.of(sheetContext).pop();
          context.push(RouteNames.cart, extra: (giftCode: giftCode)).then((_) {
            if (mounted) context.read<RewardsCubit>().refresh();
          });
        },
        onOpenReferral: () {
          Navigator.of(sheetContext).pop();
          context.push(RouteNames.referralRewards).then((_) {
            if (mounted) context.read<RewardsCubit>().refresh();
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RewardsCubit>();
    return _buildReferralNestedScaffold(context, cubit);
  }

  Widget _buildReferralNestedScaffold(
    BuildContext context,
    RewardsCubit cubit,
  ) {
    return BlocConsumer<RewardsCubit, RewardsState>(
      listenWhen: (prev, curr) => prev.summary == null && curr.summary != null,
      listener: (_, _) => _entranceCtrl.forward(from: 0),
      builder: (context, state) {
        final data = state.summary;
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.axis == Axis.vertical && mounted) {
                    final next = (notification.metrics.pixels / 110.0).clamp(
                      0.0,
                      1.0,
                    );
                    if ((next - _scrollProgress.value).abs() > 0.005) {
                      _scrollProgress.value = next;
                    }
                  }
                  return false;
                },
                child: RefreshIndicator(
                  color: AppColors.secondary,
                  onRefresh: cubit.refresh,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        RewardsCurtainDropReveal(
                          active: data != null,
                          progress: _curtainAnim,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.vertical(
                                bottom: Radius.circular(28),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _ReferralSunburstBanner(
                                  data: data,
                                  introProgress: _sunburstIntroAnim,
                                  contentProgress: _bannerContentAnim,
                                  onCopy: _copy,
                                  onShareWhatsApp: _shareWhatsApp,
                                  onShare: _share,
                                ),
                                if (state.busy && data == null)
                                  const RewardsBannerMilestoneSkeleton()
                                else if (data != null)
                                  RewardsEntrance(
                                    progress: _milestoneAnim,
                                    offsetY: 14,
                                    child: _HorizontalMilestoneStrip(
                                      totalReferrals: data.total,
                                      rewardPerFriend: data.reward,
                                      milestone5Reward: data.milestone5Reward,
                                      freeConsultationUnlocked:
                                          data.freeConsultationUnlocked,
                                      onTapMilestone: () =>
                                          _openGetGiftSheet(data: data),
                                      onBookConsult: () => context.push(
                                        RouteNames.clinicAppointment,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 640),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (state.busy && data != null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 14,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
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
                                    const RewardsReferralSkeleton(),
                                  if (data == null && !state.busy)
                                    RewardsEmptyRetryCard(
                                      onRetry: cubit.refresh,
                                    ),
                                  if (data != null)
                                    ..._referralBodyContent(data, state, cubit),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: RewardsScrollAppBar(
                  progress: _scrollProgress,
                  title: 'Refer & Get Gift',
                  onBack: () => Navigator.of(context).maybePop(),
                  actionsBuilder: (context, t) {
                    if (data?.code case final code?) {
                      final shareBgColor =
                          Color.lerp(
                            Colors.white.withValues(alpha: 0.9),
                            AppColors.background,
                            t,
                          ) ??
                          AppColors.background;
                      return [
                        Builder(
                          builder: (btnCtx) => InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _shareWhatsApp(btnCtx, code),
                            child: Container(
                              width: 35,
                              height: 35,
                              decoration: const BoxDecoration(
                                color: AppColors.whatsapp,
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Image.asset(
                                'assets/icons/whatsapp.png',
                                color: Colors.white,
                                errorBuilder: (_, _, _) => const Icon(
                                  LucideIcons.messageCircle,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Builder(
                          builder: (btnCtx) => InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _share(btnCtx, code),
                            child: Container(
                              width: 35,
                              height: 35,
                              decoration: BoxDecoration(
                                color: shareBgColor,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.share2,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ];
                    }
                    return const [];
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _referralBodyContent(
    RewardsSummary data,
    RewardsState state,
    RewardsCubit cubit,
  ) => [
    RewardsEntrance(
      progress: _card1Anim,
      child: data.applied
          ? RewardsSurfaceCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.circleCheck,
                      size: 18,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Referral code added to your account.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : data.enabled
          ? RewardsSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Have a referral code?',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap below to enter your friend’s code in an animated sheet and unlock your gift.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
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
                    icon: const Icon(LucideIcons.ticket, size: 17),
                    label: const Text(
                      'Enter referral code',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(),
    ),
    const SizedBox(height: 16),
    RewardsEntrance(
      progress: _card2Anim,
      child: _HowItWorksCard(
        rewardPerFriend: data.reward,
        inviteeReward: data.inviteeReward,
        milestone5Reward: data.milestone5Reward,
        minimumOrder: data.minimum,
        onOpenWallet: () => context.push(RouteNames.rewardsWallet),
      ),
    ),
    const SizedBox(height: 16),
    RewardsEntrance(
      progress: _card3Anim,
      child: _ReferralTermsCard(
        rewardPerFriend: data.reward,
        inviteeReward: data.inviteeReward,
        milestone5Reward: data.milestone5Reward,
        minimumOrder: data.minimum,
      ),
    ),
  ];
}

class _GetGiftBottomSheet extends StatelessWidget {
  const _GetGiftBottomSheet({
    required this.data,
    required this.entry,
    required this.onCopy,
    required this.onShare,
    required this.onUseInCart,
    required this.onOpenReferral,
  });

  final RewardsSummary data;
  final RewardActivity? entry;
  final Future<void> Function(String code) onCopy;
  final Future<void> Function(BuildContext context, String code) onShare;
  final ValueChanged<String> onUseInCart;
  final VoidCallback onOpenReferral;

  @override
  Widget build(BuildContext context) {
    final giftCode = entry?.code;
    final inviteCode = data.code;

    return RewardsSheetContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: RewardsGiftAnimation(size: 112)),
          const SizedBox(height: 6),
          Text(
            giftCode != null
                ? 'Your ₹${entry!.amount} Gift is Ready'
                : 'Invite & earn rewards',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            giftCode != null
                ? 'Apply this code in your cart on orders of ₹${entry!.minimum} or more.'
                : 'Friends get ₹${data.inviteeReward}. You earn ₹${data.reward} per friend, ₹${data.milestone5Reward} on the 5th referral, and a free consultation on the 10th after qualifying paid and delivered orders.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          if (giftCode != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      giftCode,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => onCopy(giftCode),
                    icon: const Icon(
                      LucideIcons.copy,
                      size: 18,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: () => onUseInCart(giftCode),
              icon: const Icon(LucideIcons.shoppingBag, size: 18),
              label: const Text(
                'Use gift in cart',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ] else if (inviteCode != null) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => onCopy(inviteCode),
                    icon: const Icon(LucideIcons.copy, size: 16),
                    label: const Text('Copy invite'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () => onShare(btnCtx, inviteCode),
                      icon: const Icon(LucideIcons.share2, size: 16),
                      label: const Text('Share & Earn'),
                    ),
                  ),
                ),
              ],
            ),
          ] else
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: onOpenReferral,
              child: const Text('Go to Refer & Get Gift'),
            ),
        ],
      ),
    );
  }
}

class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard({
    required this.rewardPerFriend,
    required this.inviteeReward,
    required this.milestone5Reward,
    required this.minimumOrder,
    required this.onOpenWallet,
  });

  final int rewardPerFriend;
  final int inviteeReward;
  final int milestone5Reward;
  final int minimumOrder;
  final VoidCallback onOpenWallet;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        icon: LucideIcons.share2,
        title: '1. Share your referral code',
        body:
            'Your friend enters your DH- code before their first order and gets ₹$inviteeReward welcome reward.',
      ),
      (
        icon: LucideIcons.gift,
        title: '2. Earn ₹$rewardPerFriend to ₹$milestone5Reward + Free Consult',
        body:
            'Friends 1–4 & 6–9 give you ₹$rewardPerFriend each, 5th friend gives ₹$milestone5Reward bonus, and 10th friend unlocks a Free Consultation Appointment after their ₹$minimumOrder+ order is delivered.',
      ),
      (
        icon: LucideIcons.wallet,
        title: '3. Credited to your in-app Wallet',
        body: 'All winning money is added straight to your Dr. Hair Wallet and can only be used inside the app for shop orders & kits (not withdrawable to bank/UPI).',
      ),
    ];

    return RewardsSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.sparkles, size: 18, color: AppColors.secondary),
              SizedBox(width: 8),
              Text(
                'How rewards work',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    steps[i].icon,
                    size: 16,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].body,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReferralTermsCard extends StatefulWidget {
  const _ReferralTermsCard({
    required this.rewardPerFriend,
    required this.inviteeReward,
    required this.milestone5Reward,
    required this.minimumOrder,
  });

  final int rewardPerFriend;
  final int inviteeReward;
  final int milestone5Reward;
  final int minimumOrder;

  @override
  State<_ReferralTermsCard> createState() => _ReferralTermsCardState();
}

class _ReferralTermsCardState extends State<_ReferralTermsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final terms = [
      'Friends 1–4 & 6–9: Sender earns ₹${widget.rewardPerFriend} in-app Wallet reward per qualifying referral.',
      '5th Friend Bonus: Sender earns ₹${widget.milestone5Reward} in-app Wallet reward.',
      '10th Friend Milestone: Sender unlocks a Free Doctor Consultation Appointment.',
      'Code User (Friend): Receives ₹${widget.inviteeReward} reward when entering your referral code before their first order.',
      'Qualification: Invitee must place a Cashfree order of ₹${widget.minimumOrder} or more, and the order must be paid and delivered without refund.',
      'Where Money Goes: All winning money is added to your Dr. Hair Wallet (Profile → Wallet).',
      'In-App Use Only: Wallet rewards can only be redeemed inside the Dr. Hair app on product orders (one gift code per order) and cannot be withdrawn to a bank account or UPI.',
    ];

    return RewardsSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.fileText,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Referral Terms & Conditions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(
                      LucideIcons.chevronDown,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 240),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Tap to view full reward tiers, wallet rules, and eligibility.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final rule in terms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Icon(
                              LucideIcons.circleCheck,
                              size: 13,
                              color: AppColors.secondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              rule,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.45,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferralSunburstBanner extends StatelessWidget {
  const _ReferralSunburstBanner({
    required this.data,
    required this.introProgress,
    required this.contentProgress,
    required this.onCopy,
    required this.onShareWhatsApp,
    required this.onShare,
  });

  final RewardsSummary? data;
  final Animation<double> introProgress;
  final Animation<double> contentProgress;
  final Future<void> Function(String code) onCopy;
  final Future<void> Function(BuildContext context, String code)
  onShareWhatsApp;
  final Future<void> Function(BuildContext context, String code) onShare;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top + kToolbarHeight - 4;
    final code = data?.code;
    final enabled = data?.enabled ?? true;
    final reward = data?.reward ?? 50;
    final milestone5 = data?.milestone5Reward ?? 100;
    final inviteeReward = data?.inviteeReward ?? 20;
    final earningsLabel = reward == milestone5
        ? 'Earn ₹$reward per friend'
        : 'Earn ₹$reward–₹$milestone5';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF142D4F), Color(0xFF1A365D), Color(0xFF0E6E68)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: Stack(
          children: [
            Positioned.fill(
              child: RewardsSunburstBackground(
                active: data != null,
                introProgress: introProgress,
              ),
            ),
            RewardsEntrance(
              active: data != null,
              progress: contentProgress,
              offsetY: 16,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad, 20, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      RewardsGiftAnimation(
                        size: MediaQuery.sizeOf(context).width < 360
                            ? 125
                            : 132,
                        assetPath: 'assets/animations/referral_gift.json',
                        semanticLabel:
                            'A gift box opening to reveal a referral reward',
                      ),
                      const SizedBox(height: 16),
                      Text(
                        enabled ? 'Refer a Friend' : 'Referrals Paused',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.6,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        enabled
                            ? '$earningsLabel + Free Consult*'
                            : 'Existing wallet gifts remain active',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF85DED1),
                        ),
                      ),
                      if (enabled) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Friend gets ₹$inviteeReward on their first order',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                      if (code != null) ...[
                        const SizedBox(height: 18),

                        Center(
                          child: Container(
                            height: 46,
                            width: 260,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                SizedBox(width: 30),
                                Expanded(
                                  child: Text(
                                    code,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(14),
                                  ),
                                  onTap: () => onCopy(code),
                                  child: Container(
                                    width: 45,

                                    decoration: BoxDecoration(
                                      // color: AppColors.secondary.withValues(
                                      //   alpha: 0.14,
                                      // ),
                                      borderRadius:
                                          const BorderRadius.horizontal(
                                            right: Radius.circular(14),
                                          ),
                                    ),
                                    child: const Icon(
                                      LucideIcons.copy,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalMilestoneStrip extends StatelessWidget {
  const _HorizontalMilestoneStrip({
    required this.totalReferrals,
    required this.rewardPerFriend,
    required this.milestone5Reward,
    required this.freeConsultationUnlocked,
    required this.onTapMilestone,
    required this.onBookConsult,
  });

  final int totalReferrals;
  final int rewardPerFriend;
  final int milestone5Reward;
  final bool freeConsultationUnlocked;
  final VoidCallback onTapMilestone;
  final VoidCallback onBookConsult;

  @override
  Widget build(BuildContext context) {
    final completed = totalReferrals.clamp(0, 10);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 5),
          SizedBox(
            height: 60,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(30),
              ),
              child: ListView.separated(
                padding: EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: 10,
                separatorBuilder: (_, _) => Center(
                  child: Container(
                    width: 18,
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
                itemBuilder: (context, index) {
                  final step = index + 1;
                  final unlocked = completed >= step;
                  final isNext = completed + 1 == step;
                  final isFifth = step == 5;
                  final isTenth = step == 10;
                  final rewardLabel = isTenth
                      ? 'Free Consult'
                      : isFifth
                      ? '₹$milestone5Reward'
                      : '₹$rewardPerFriend';

                  return GestureDetector(
                    onTap: onTapMilestone,
                    child: SizedBox(
                      width: isTenth ? 76 : 52,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: unlocked
                                  ? const Color(0xFF0D9488)
                                  : isNext
                                  ? const Color(0xFF2DD4BF)
                                        .withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.08),
                              border: Border.all(
                                color: unlocked || isNext
                                    ? const Color(0xFF2DD4BF)
                                    : Colors.white.withValues(alpha: 0.24),
                                width: isNext ? 2 : 1.3,
                              ),
                            ),
                            child: Center(
                              child: unlocked
                                  ? const Icon(
                                      LucideIcons.check,
                                      size: 17,
                                      color: Colors.white,
                                    )
                                  : isTenth
                                  ? Icon(
                                      LucideIcons.stethoscope,
                                      size: 16,
                                      color: isNext
                                          ? const Color(0xFF85DED1)
                                          : Colors.white70,
                                    )
                                  : isFifth
                                  ? Icon(
                                      LucideIcons.gift,
                                      size: 16,
                                      color: isNext
                                          ? const Color(0xFF85DED1)
                                          : Colors.white70,
                                    )
                                  : Text(
                                      '$step',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: isNext
                                            ? const Color(0xFF85DED1)
                                            : Colors.white70,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            rewardLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: unlocked
                                  ? const Color(0xFF85DED1)
                                  : Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
