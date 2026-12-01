import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_motion.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/services/network_connection_service.dart';
import '../../../../core/storage/app_local_cache.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../viewmodels/auth_cubit.dart';
import '../viewmodels/auth_state.dart';

/// Selects the first patient destination after restoring or completing auth.
/// Patients with a pending first assessment need a usable gender on file; this
/// also covers cold restarts where the original social provider is unavailable.
String resolveSplashDestination(
  AuthState authState, {
  required bool cachedCompleted,
  required bool cachedSkipped,
}) {
  final hasAssessment = authState.hasCompletedAssessment || cachedCompleted;
  final gender = authState.user?.gender?.trim().toLowerCase();
  final hasUsableGender = const {
    'female',
    'male',
    'non-binary',
    'prefer not to say',
  }.contains(gender);
  final needsAssessment = authState.nextStep == 'ASSESSMENT' || !hasAssessment;

  if (hasAssessment &&
      (authState.requiresProfileCompletion ||
          authState.nextStep == 'COMPLETE_PROFILE')) {
    return RouteNames.completeProfile;
  }

  if (authState.isAuthenticated && needsAssessment && !hasUsableGender) {
    return Uri(
      path: RouteNames.completeProfile,
      queryParameters: {
        'requireGender': 'true',
        'redirect': RouteNames.hairTest,
      },
    ).toString();
  }

  if (authState.requiresProfileCompletion ||
      authState.nextStep == 'COMPLETE_PROFILE') {
    return RouteNames.completeProfile;
  }
  if (authState.isAuthenticated) {
    if (needsAssessment && !cachedSkipped) return RouteNames.hairTest;
    return RouteNames.mainShell;
  }
  return RouteNames.signin;
}

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    // Keep the logo entrance brief so it does not delay app startup.
    _controller = AnimationController(vsync: this, duration: AppMotion.entrance)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _onSplashComplete();
        }
      });

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.025),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.easeOut));
    _scaleAnimation = Tween<double>(
      begin: 0.98,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.easeOut));

    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onSplashComplete() async {
    if (!mounted || _hasNavigated) return;

    // Check internet connectivity via connectivity_plus & DNS verification
    final isOnline = await NetworkConnectionService.instance.hasInternet();
    if (!mounted || _hasNavigated) return;

    if (!isOnline) {
      _hasNavigated = true;
      context.go(RouteNames.noInternet);
      return;
    }

    final authState = context.read<AuthCubit>().state;
    if (authState.status == AuthStatus.loading) {
      return;
    }
    if (authState.status == AuthStatus.failure) {
      await _continueToSignIn();
      return;
    }
    _hasNavigated = true;
    final cachedCompleted =
        AppLocalCache.instance.getBool('has_completed_hair_test') ?? false;
    final cachedSkipped =
        AppLocalCache.instance.getBool('has_skipped_hair_test') ?? false;
    context.go(
      resolveSplashDestination(
        authState,
        cachedCompleted: cachedCompleted,
        cachedSkipped: cachedSkipped,
      ),
    );
  }

  Future<void> _continueToSignIn() async {
    if (!mounted || _hasNavigated) return;
    final isOnline = await NetworkConnectionService.instance.hasInternet();
    if (!mounted || _hasNavigated) return;
    if (!isOnline) {
      _hasNavigated = true;
      context.go(RouteNames.noInternet);
      return;
    }
    _hasNavigated = true;
    context.go(RouteNames.signin);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (!_hasNavigated && _controller.isCompleted) {
          if (state.status == AuthStatus.failure) {
            _continueToSignIn();
          } else if (state.status != AuthStatus.loading) {
            _onSplashComplete();
          }
        }
      },
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) => Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: authState.status == AuthStatus.failure
                ? null
                : _onSplashComplete,
            child: Stack(
              children: [
                // 1. Neutral clinical background
                Positioned.fill(child: ColoredBox(color: AppColors.background)),

                // 2. Pure, Minimal Centered Emblem and Branding
                SafeArea(
                  child: Center(
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: Image.asset(
                            'assets/images/icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Center(
                                  child: Text(
                                    'DH',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            width: 180,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Error Retry Card (if session restore fails)
                if (authState.status == AuthStatus.failure)
                  Positioned.fill(
                    child: ColoredBox(
                      color: const Color(0xFFF8FAFC).withValues(alpha: 0.94),
                      child: SafeArea(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: AppCard(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      LucideIcons.wifi,
                                      color: AppColors.secondaryDark,
                                      size: 28,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Could not restore your session',
                                      style: TextStyle(
                                        color: AppColors.primaryDark,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      authState.errorMessage ?? 'Check your connection and try again.',
                                      style: const TextStyle(
                                        color: AppColors.secondaryDark,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 22),
                                    AppButton(
                                      height: 46,
                                      text: 'Try again',
                                      icon: const Icon(
                                        LucideIcons.rotateCw,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      variant: AppButtonVariant.filled,
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      onPressed: context
                                          .read<AuthCubit>()
                                          .restoreSession,
                                    ),
                                    Align(
                                      alignment: Alignment.center,
                                      child: TextButton(
                                        onPressed: _continueToSignIn,
                                        child: const Text('Sign in with phone'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
