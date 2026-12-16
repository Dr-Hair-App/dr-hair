import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../core/constants/app_colors.dart';
import 'rewards_components.dart';

/// Smooth fade-and-slide entrance wrapper that respects system reduced-motion.
/// Pass [progress] to synchronize multiple widgets to a single master
/// [AnimationController] without extra controllers or timer drift.
class RewardsEntrance extends StatefulWidget {
  const RewardsEntrance({
    super.key,
    required this.child,
    this.progress,
    this.active = true,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offsetY = 22,
    this.scaleBegin = 1.0,
    this.curve = Curves.easeOutCubic,
  });

  final Widget child;
  final Animation<double>? progress;
  final bool active;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final double scaleBegin;
  final Curve curve;

  @override
  State<RewardsEntrance> createState() => _RewardsEntranceState();
}

class _RewardsEntranceState extends State<RewardsEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _ownedCurved;

  Animation<double> get _animation =>
      widget.progress ?? _ownedCurved ?? const AlwaysStoppedAnimation(1.0);

  @override
  void initState() {
    super.initState();
    if (widget.progress == null) {
      _controller = AnimationController(
        vsync: this,
        duration: widget.duration,
      );
      _ownedCurved = CurvedAnimation(
        parent: _controller!,
        curve: widget.curve,
      );
      if (widget.active) {
        _start();
      }
    }
  }

  @override
  void didUpdateWidget(covariant RewardsEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress == null && !oldWidget.active && widget.active) {
      _start();
    }
  }

  void _start() {
    final ctrl = _controller;
    if (ctrl == null) return;
    if (widget.delay == Duration.zero) {
      ctrl.forward(from: 0);
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted && widget.active) ctrl.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final t = _animation.value.clamp(0.0, 1.0);
          final translated = Transform.translate(
            offset: Offset(0, (1 - t) * widget.offsetY),
            child: child,
          );
          return Opacity(
            opacity: t,
            child: widget.scaleBegin == 1.0
                ? translated
                : Transform.scale(
                    scale: widget.scaleBegin + (1 - widget.scaleBegin) * t,
                    child: translated,
                  ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Curtain-like top-to-bottom drop reveal for the hero banner on first build.
class RewardsCurtainDropReveal extends StatefulWidget {
  const RewardsCurtainDropReveal({
    super.key,
    required this.child,
    this.progress,
    this.active = true,
    this.duration = const Duration(milliseconds: 700),
  });

  final Widget child;
  final Animation<double>? progress;
  final bool active;
  final Duration duration;

  @override
  State<RewardsCurtainDropReveal> createState() =>
      _RewardsCurtainDropRevealState();
}

class _RewardsCurtainDropRevealState extends State<RewardsCurtainDropReveal>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _ownedCurved;

  Animation<double> get _animation =>
      widget.progress ?? _ownedCurved ?? const AlwaysStoppedAnimation(1.0);

  @override
  void initState() {
    super.initState();
    if (widget.progress == null) {
      _controller = AnimationController(
        vsync: this,
        duration: widget.duration,
      );
      _ownedCurved = CurvedAnimation(
        parent: _controller!,
        curve: Curves.easeOutCubic,
      );
      if (widget.active) {
        _controller!.forward();
      }
    }
  }

  @override
  void didUpdateWidget(covariant RewardsCurtainDropReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress == null && !oldWidget.active && widget.active) {
      _controller?.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final t = _animation.value.clamp(0.0, 1.0);
          if (t >= 0.999) {
            return child!;
          }
          return ClipPath(
            clipper: _CurtainDropClipper(progress: t),
            child: CustomPaint(
              foregroundPainter: _CurtainHemPainter(progress: t),
              child: Opacity(
                opacity: (0.25 + t * 0.75).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * -24),
                  child: child,
                ),
              ),
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _CurtainDropClipper extends CustomClipper<Path> {
  const _CurtainDropClipper({required this.progress});

  final double progress;

  @override
  Path getClip(Size size) {
    final revealedHeight = size.height * progress;
    final drapeBow = math.sin(progress * math.pi) * 24;
    final sideY = (revealedHeight - drapeBow * 0.35).clamp(0.0, size.height);
    final midY = (revealedHeight + drapeBow).clamp(0.0, size.height);

    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, sideY)
      ..quadraticBezierTo(size.width * 0.5, midY, 0, sideY)
      ..close();
  }

  @override
  bool shouldReclip(covariant _CurtainDropClipper oldClipper) =>
      oldClipper.progress != progress;
}

class _CurtainHemPainter extends CustomPainter {
  const _CurtainHemPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1 - progress).clamp(0.0, 1.0);
    if (fade <= 0.01) return;

    final revealedHeight = size.height * progress;
    final drapeBow = math.sin(progress * math.pi) * 24;
    final sideY = (revealedHeight - drapeBow * 0.35).clamp(0.0, size.height);
    final midY = (revealedHeight + drapeBow).clamp(0.0, size.height);

    final path = Path()
      ..moveTo(0, sideY)
      ..quadraticBezierTo(size.width * 0.5, midY, size.width, sideY);

    final hemPaint = Paint()
      ..color = const Color(0xFF85DED1).withValues(alpha: 0.45 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(path, hemPaint);
  }

  @override
  bool shouldRepaint(covariant _CurtainHemPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Animated sunburst rays, first-build radial ripple + shimmer sweep, and
/// ambient glowing orbs drawn with [CustomPaint] and [AnimatedBuilder].
class RewardsSunburstBackground extends StatefulWidget {
  const RewardsSunburstBackground({
    super.key,
    this.introProgress,
    this.active = true,
    this.duration = const Duration(seconds: 26),
    this.introDuration = const Duration(milliseconds: 1200),
    this.rayCount = 16,
    this.glowColor = AppColors.secondary,
    this.rayColor = Colors.white,
  });

  final Animation<double>? introProgress;
  final bool active;
  final Duration duration;
  final Duration introDuration;
  final int rayCount;
  final Color glowColor;
  final Color rayColor;

  @override
  State<RewardsSunburstBackground> createState() =>
      _RewardsSunburstBackgroundState();
}

class _RewardsSunburstBackgroundState extends State<RewardsSunburstBackground>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  AnimationController? _ownedIntroController;

  @override
  void initState() {
    super.initState();
    _ambientController.repeat();
    if (widget.introProgress == null) {
      _ownedIntroController = AnimationController(
        vsync: this,
        duration: widget.introDuration,
      );
      if (widget.active) {
        _ownedIntroController!.forward();
      }
    }
  }

  @override
  void didUpdateWidget(covariant RewardsSunburstBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.introProgress == null && !oldWidget.active && widget.active) {
      _ownedIntroController?.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _ownedIntroController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      if (_ambientController.isAnimating) _ambientController.stop();
      if (_ownedIntroController?.isAnimating ?? false) {
        _ownedIntroController!.stop();
      }
    } else {
      if (!_ambientController.isAnimating) _ambientController.repeat();
    }

    final introAnim = widget.introProgress ?? _ownedIntroController;
    final merged = introAnim == null
        ? _ambientController
        : Listenable.merge([_ambientController, introAnim]);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: merged,
        builder: (context, _) {
          final rawIntro = introAnim?.value ?? 1.0;
          final curvedIntro = widget.introProgress != null
              ? rawIntro
              : Curves.easeOutCubic.transform(rawIntro);
          return CustomPaint(
            painter: _RewardsSunburstPainter(
              progress: disableMotion ? 0 : _ambientController.value,
              introProgress: disableMotion ? 1 : curvedIntro,
              rayCount: widget.rayCount,
              glowColor: widget.glowColor,
              rayColor: widget.rayColor,
            ),
          );
        },
      ),
    );
  }
}

class _RewardsSunburstPainter extends CustomPainter {
  const _RewardsSunburstPainter({
    required this.progress,
    required this.introProgress,
    required this.rayCount,
    required this.glowColor,
    required this.rayColor,
  });

  final double progress;
  final double introProgress;
  final int rayCount;
  final Color glowColor;
  final Color rayColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.28);
    final radius = size.longestSide * 1.1;
    final angleShift = progress * math.pi * 2;
    final pulse = math.sin(progress * math.pi * 2);

    // 1. Soft radial glow that blooms on first build.
    final glowScale = 0.45 + 0.55 * introProgress;
    final glowPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              glowColor.withValues(
                alpha: (0.17 + pulse * 0.035) * introProgress,
              ),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: center,
              radius: size.width * 0.68 * glowScale,
            ),
          );
    canvas.drawCircle(center, size.width * 0.68 * glowScale, glowPaint);

    // 2. Rotating sunburst rays fanning out smoothly.
    final rayAlpha = 0.035 * introProgress;
    final rayPaint = Paint()
      ..color = rayColor.withValues(alpha: rayAlpha)
      ..style = PaintingStyle.fill;

    final step = (math.pi * 2) / rayCount;
    final rayRadius = radius * (0.35 + 0.65 * introProgress);
    for (var i = 0; i < rayCount; i++) {
      final start = i * step + angleShift;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(start) * rayRadius,
          center.dy + math.sin(start) * rayRadius,
        )
        ..lineTo(
          center.dx + math.cos(start + step * 0.45) * rayRadius,
          center.dy + math.sin(start + step * 0.45) * rayRadius,
        )
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    // 3. First-build expanding concentric ripple rings & sparkle burst.
    if (introProgress < 0.999) {
      final rippleFade = (1 - introProgress).clamp(0.0, 1.0);
      for (var ring = 0; ring < 2; ring++) {
        final ringT = ((introProgress - ring * 0.16) / 0.84).clamp(0.0, 1.0);
        if (ringT <= 0) continue;
        final ringPaint = Paint()
          ..color = const Color(0xFF85DED1)
              .withValues(alpha: 0.28 * (1 - ringT))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1 - ringT * 0.5);
        canvas.drawCircle(center, 24 + size.width * 0.52 * ringT, ringPaint);
      }

      // Diagonal shimmer sweep across banner on initial build.
      final sweepX = -size.width * 0.35 + size.width * 1.7 * introProgress;
      final sweepPaint = Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.transparent,
                rayColor.withValues(alpha: 0.14 * rippleFade),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromLTWH(sweepX, 0, size.width * 0.38, size.height),
            );
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), sweepPaint);

      // Sparkle particles radiating from center during intro.
      const particleCount = 10;
      final sparklePaint = Paint()..style = PaintingStyle.fill;
      for (var i = 0; i < particleCount; i++) {
        final angle = (i / particleCount) * math.pi * 2 + 0.3;
        final dist = (28 + (i % 3) * 18) + introProgress * (70 + (i % 4) * 16);
        final pos = Offset(
          center.dx + math.cos(angle) * dist,
          center.dy + math.sin(angle) * dist * 0.72,
        );
        sparklePaint.color = (i.isEven ? const Color(0xFF85DED1) : rayColor)
            .withValues(alpha: 0.45 * rippleFade);
        canvas.drawCircle(pos, 2.6 - introProgress * 1.1, sparklePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RewardsSunburstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.introProgress != introProgress ||
      oldDelegate.rayCount != rayCount ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.rayColor != rayColor;
}

/// Transparent-to-white scroll-driven AppBar with light elevation shadow.
class RewardsScrollAppBar extends StatelessWidget {
  const RewardsScrollAppBar({
    super.key,
    required this.progress,
    required this.title,
    required this.onBack,
    this.actionsBuilder,
  });

  final ValueListenable<double> progress;
  final String title;
  final VoidCallback onBack;
  final List<Widget> Function(BuildContext context, double progress)?
  actionsBuilder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      builder: (context, t, _) {
        final bgColor = Color.lerp(Colors.transparent, Colors.white, t);
        final iconColor =
            Color.lerp(Colors.white, AppColors.primary, t) ?? AppColors.primary;
        final titleOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
        final titleOffsetY = (1 - titleOpacity) * 6;

        return Container(
          decoration: BoxDecoration(
            color: bgColor,
            //
            boxShadow: t > 0.05
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07 * t),
                      blurRadius: 12 * t,
                      offset: Offset(0, 4 * t),
                    ),
                  ]
                : const [],
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: kToolbarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: onBack,
                      icon: Icon(LucideIcons.arrowLeft, color: iconColor),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Opacity(
                        opacity: titleOpacity,
                        child: Transform.translate(
                          offset: Offset(0, titleOffsetY),
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (actionsBuilder != null) ...actionsBuilder!(context, t),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dark-header milestone strip placeholder shown while initial referral data loads.
class RewardsBannerMilestoneSkeleton extends StatelessWidget {
  const RewardsBannerMilestoneSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      effect: ShimmerEffect(
        baseColor: Colors.white.withValues(alpha: 0.14),
        highlightColor: Colors.white.withValues(alpha: 0.30),
        duration: const Duration(milliseconds: 1250),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
        child: SizedBox(
          height: 76,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              5,
              (_) => const SizedBox(
                width: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Bone.circle(size: 40),
                    SizedBox(height: 6),
                    Bone.text(words: 1, fontSize: 10.5),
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

/// Polished, 1:1 aligned page skeletonizer matching the referral screen cards.
class RewardsReferralSkeleton extends StatelessWidget {
  const RewardsReferralSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      effect: const ShimmerEffect(
        baseColor: Color(0xFFE6ECF3),
        highlightColor: Color(0xFFF6F9FC),
        duration: Duration(milliseconds: 1250),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _skeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Bone.text(words: 3, fontSize: 15),
                const SizedBox(height: 8),
                const Bone.text(words: 8, fontSize: 12.5),
                const SizedBox(height: 14),
                Bone.button(
                  width: double.infinity,
                  height: 46,
                  borderRadius: BorderRadius.circular(999),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _skeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Bone.square(
                      size: 34,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 10),
                    const Bone.text(words: 3, fontSize: 15.5),
                  ],
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < 3; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Bone.circle(size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Bone.text(words: i == 2 ? 4 : 3, fontSize: 13.5),
                            const SizedBox(height: 6),
                            const Bone.text(words: 6, fontSize: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (i < 2) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _skeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Bone.square(
                      size: 34,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(child: Bone.text(words: 3, fontSize: 15.5)),
                    const Bone.circle(size: 22),
                  ],
                ),
                const SizedBox(height: 14),
                const Bone.text(words: 7, fontSize: 12.5),
                const SizedBox(height: 8),
                const Bone.text(words: 5, fontSize: 12.5),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _skeletonCard({required Widget child}) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
      border: Border.all(color: AppColors.border),
      boxShadow: const [RewardsTheme.cardShadow],
    ),
    child: child,
  );
}

/// Polished, 1:1 aligned page skeletonizer for the Wallet screen while loading.
class RewardsWalletSkeleton extends StatelessWidget {
  const RewardsWalletSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      effect: const ShimmerEffect(
        baseColor: Color(0xFFE6ECF3),
        highlightColor: Color(0xFFF6F9FC),
        duration: Duration(milliseconds: 1250),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(RewardsTheme.cardRadius),
              border: Border.all(color: AppColors.border),
              boxShadow: const [RewardsTheme.cardShadow],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Bone.text(words: 1, fontSize: 34),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Bone.button(
                        height: 44,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Bone.button(
                        height: 44,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(
              3,
              (index) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < 2 ? 10 : 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Column(
                      children: [
                        Bone.circle(size: 36),
                        SizedBox(height: 7),
                        Bone.text(words: 1, fontSize: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: List.generate(
                3,
                (_) => Expanded(
                  child: Center(child: Bone.text(words: 1, fontSize: 13)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 3; i++) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Bone.square(
                    size: 42,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Bone.text(words: 3, fontSize: 14),
                        SizedBox(height: 6),
                        Bone.text(words: 5, fontSize: 12),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Bone.text(words: 1, fontSize: 15),
                ],
              ),
            ),
            if (i < 2) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
