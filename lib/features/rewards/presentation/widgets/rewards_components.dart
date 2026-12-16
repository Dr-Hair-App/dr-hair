import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../rewards_cubit.dart';

/// Feature-level design tokens keep Wallet and Refer & Earn visually aligned.
abstract final class RewardsTheme {
  static const cardRadius = 22.0;
  static const controlRadius = 16.0;
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primary, AppColors.primary800, Color(0xFF0E6E68)],
  );
  static const progressGradient = LinearGradient(
    colors: [AppColors.secondary, Color(0xFF38B2A6)],
  );
  static const cardShadow = BoxShadow(
    color: Color(0x121A365D),
    blurRadius: 20,
    offset: Offset(0, 8),
  );
}

class RewardsGiftAnimation extends StatefulWidget {
  const RewardsGiftAnimation({
    super.key,
    this.size = 85,
    this.assetPath = 'assets/animations/referral_gift.json',
    this.semanticLabel = 'A gift being shared between friends',
  });

  final double size;
  final String assetPath;
  final String semanticLabel;

  @override
  State<RewardsGiftAnimation> createState() => _RewardsGiftAnimationState();
}

class _RewardsGiftAnimationState extends State<RewardsGiftAnimation>
    with TickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener(_handleStatus);

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      // The Lottie has a short reveal followed by a seamless idle loop.
      _controller.repeat(min: 0.5, max: 1.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motionEnabled = !MediaQuery.disableAnimationsOf(context);
    return SizedBox.square(
      dimension: widget.size,
      child: Semantics(
        image: true,
        label: widget.semanticLabel,
        child: ExcludeSemantics(
          child: Lottie.asset(
            widget.assetPath,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
            controller: _controller,
            animate: motionEnabled,
            onLoaded: (composition) {
              _controller.duration = composition.duration;
              if (motionEnabled) {
                _controller.forward(from: 0);
              } else {
                // Show the settled illustration without moving it.
                _controller.value = 0.5;
              }
            },
            errorBuilder: (_, _, _) => DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.gift,
                size: widget.size * 0.45,
                color: AppColors.secondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RewardsHeroCard extends StatelessWidget {
  const RewardsHeroCard({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.helper,
    required this.primaryActionLabel,
    required this.primaryIcon,
    required this.onPrimaryTap,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String helper;
  final String primaryActionLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimaryTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
        gradient: RewardsTheme.heroGradient,
        boxShadow: [RewardsTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: Color(0xFF9CE6DC),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.6,
                        height: 1.08,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.13),
                  ),
                ),
                child: const RewardsGiftAnimation(size: 96),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            helper,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF19A99B),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    RewardsTheme.controlRadius,
                  ),
                ),
              ),
              onPressed: onPrimaryTap,
              icon: Icon(primaryIcon, size: 18),
              label: Text(
                primaryActionLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RewardsProgressCard extends StatelessWidget {
  const RewardsProgressCard({
    super.key,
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
    final progress = completed / 10;
    final remaining = 10 - completed;
    final motionEnabled = !MediaQuery.disableAnimationsOf(context);
    final animationDuration = motionEnabled
        ? const Duration(milliseconds: 850)
        : Duration.zero;

    return Semantics(
      label: 'Referral progress: $completed of 10 friends',
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
          boxShadow: [RewardsTheme.cardShadow],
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
                    color: AppColors.secondary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    LucideIcons.users,
                    size: 19,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Text(
                    'Referral progress',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary50,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$completed / 10',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              completed >= 10
                  ? 'Your free doctor consultation is ready.'
                  : '$remaining more ${remaining == 1 ? 'friend' : 'friends'} to unlock your free consultation.',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 19),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: AppColors.primary50),
                    TweenAnimationBuilder<double>(
                      key: ValueKey(completed),
                      tween: Tween<double>(begin: 0, end: progress),
                      duration: animationDuration,
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: value,
                          heightFactor: 1,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RewardsTheme.progressGradient,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 13),
            Row(
              children: List.generate(10, (index) {
                final step = index + 1;
                final unlocked = completed >= step;
                final milestone = step == 5 || step == 10;
                final icon = step == 5
                    ? LucideIcons.gift
                    : step == 10
                    ? LucideIcons.stethoscope
                    : null;
                return Expanded(
                  child: Center(
                    child: Semantics(
                      button: true,
                      label: step == 5
                          ? 'Fifth referral: ₹$milestone5Reward bonus'
                          : step == 10
                          ? 'Tenth referral: free consultation'
                          : 'Referral $step',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onTapMilestone,
                        child: AnimatedContainer(
                          duration: motionEnabled
                              ? const Duration(milliseconds: 260)
                              : Duration.zero,
                          width: milestone ? 28 : 23,
                          height: milestone ? 28 : 23,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: unlocked
                                ? AppColors.secondary
                                : milestone
                                ? AppColors.secondary.withValues(alpha: 0.1)
                                : AppColors.surface,
                            border: Border.all(
                              color: unlocked || milestone
                                  ? AppColors.secondary
                                  : AppColors.border,
                              width: milestone ? 1.5 : 1,
                            ),
                          ),
                          child: Center(
                            child: unlocked
                                ? const Icon(
                                    LucideIcons.check,
                                    size: 12,
                                    color: Colors.white,
                                  )
                                : icon != null
                                ? Icon(
                                    icon,
                                    size: 12,
                                    color: AppColors.secondary,
                                  )
                                : Text(
                                    '$step',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _RewardsMilestoneTile(
                    icon: LucideIcons.gift,
                    eyebrow: '5 FRIENDS',
                    title: '₹$milestone5Reward bonus',
                    unlocked: completed >= 5,
                    onTap: onTapMilestone,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RewardsMilestoneTile(
                    icon: LucideIcons.stethoscope,
                    eyebrow: '10 FRIENDS',
                    title: 'Free consult',
                    unlocked: freeConsultationUnlocked || completed >= 10,
                    onTap: onTapMilestone,
                  ),
                ),
              ],
            ),
            if (freeConsultationUnlocked) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onBookConsult,
                  icon: const Icon(LucideIcons.calendarCheck, size: 17),
                  label: const Text('Book free consultation'),
                ),
              ),
            ],
            if (completed < 5 && rewardPerFriend > 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Earn ₹$rewardPerFriend for each qualifying referral.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RewardsMilestoneTile extends StatelessWidget {
  const _RewardsMilestoneTile({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.unlocked,
    required this.onTap,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: unlocked
          ? AppColors.secondary.withValues(alpha: 0.08)
          : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(RewardsTheme.controlRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RewardsTheme.controlRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: unlocked ? AppColors.secondary : AppColors.primary600,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: unlocked
                            ? AppColors.secondary
                            : AppColors.primary,
                      ),
                    ),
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

class RewardsSheetContainer extends StatelessWidget {
  const RewardsSheetContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class RewardsSurfaceCard extends StatelessWidget {
  const RewardsSurfaceCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
        boxShadow: const [RewardsTheme.cardShadow],
      ),
      child: child,
    );
  }
}

class RewardsEmptyRetryCard extends StatelessWidget {
  const RewardsEmptyRetryCard({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return RewardsSurfaceCard(
      child: Column(
        children: [
          const RewardsGiftAnimation(size: 80),
          const SizedBox(height: 8),
          const Text(
            'Could not load rewards',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class RewardsErrorBanner extends StatelessWidget {
  const RewardsErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circleAlert,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showApplyReferralBottomSheet(
  BuildContext context,
  RewardsCubit cubit, {
  required TextEditingController controller,
  required GlobalKey<FormState> formKey,
}) {
  return showAppleBottomSheet<void>(
    context,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: RewardsSheetContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: RewardsGiftAnimation(size: 86)),
            const SizedBox(height: 8),
            const Text(
              'Enter referral code',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter a friend’s 10-character code to unlock ₹20 off on your first eligible order.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Form(
              key: formKey,
              child: TextFormField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Referral code',
                  hintText: 'DH-XXXXXXX',
                  prefixIcon: const Icon(LucideIcons.ticket, size: 18),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
                textCapitalization: TextCapitalization.characters,
                maxLength: 10,
                validator: (value) =>
                    RegExp(r'^DH-[0-9A-F]{7}$')
                        .hasMatch((value ?? '').trim().toUpperCase())
                    ? null
                    : 'Enter a valid 10-character referral code.',
              ),
            ),
            const SizedBox(height: 12),
            BlocBuilder<RewardsCubit, RewardsState>(
              bloc: cubit,
              builder: (context, state) => FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: state.busy
                    ? null
                    : () async {
                        if (formKey.currentState!.validate()) {
                          await cubit.apply(controller.text.trim());
                          if (sheetContext.mounted &&
                              cubit.state.error == null) {
                            Navigator.of(sheetContext).pop();
                          }
                        }
                      },
                icon: const Icon(LucideIcons.sparkles, size: 18),
                label: const Text(
                  'Apply referral code',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
