import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_motion.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_form_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/custom_cached_image.dart';
import '../../../../core/widgets/photo_source_bottom_sheet.dart';
import '../../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../domain/models/hair_photo_analysis.dart';
import '../viewmodels/hair_test_cubit.dart';
import '../viewmodels/hair_test_state.dart';
import '../viewmodels/assessment_gender_config.dart';
import 'assessment_report_view.dart';
import '../widgets/ai_analysis_loading_overlay.dart';
import '../localization/assessment_form_strings.dart';

export 'assessment_report_view.dart';

class HairTestView extends StatefulWidget {
  final HairTestCubit? cubit;

  const HairTestView({super.key, this.cubit});

  @override
  State<HairTestView> createState() => _HairTestViewState();
}

class _HairTestViewState extends State<HairTestView> {
  @override
  Widget build(BuildContext context) {
    if (widget.cubit != null) {
      return BlocProvider.value(
        value: widget.cubit!,
        child: const _HairTestContent(loadDraft: false),
      );
    }
    final existingCubit = context.read<HairTestCubit?>();
    if (existingCubit != null) {
      return const _HairTestContent();
    }
    return BlocProvider(
      create: (_) => HairTestCubit(),
      child: const _HairTestContent(),
    );
  }
}

class _HairTestContent extends StatefulWidget {
  final bool loadDraft;
  const _HairTestContent({this.loadDraft = true});

  @override
  State<_HairTestContent> createState() => _HairTestContentState();
}

class _HairTestContentState extends State<_HairTestContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cubit = context.read<HairTestCubit>();
      if (widget.loadDraft &&
          !cubit.state.isSubmitted &&
          !cubit.state.isCompleted &&
          cubit.state.currentStep == 0) {
        await cubit.loadSavedState();
      }
      if (!mounted || cubit.isClosed) return;
      cubit.prefillGender(context.read<AuthCubit?>()?.state.user?.gender);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HairTestCubit, HairTestState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          final cubit = context.read<HairTestCubit>();
          AppToast.show(
            context,
            SnackBar(
              content: Text(
                AssessmentFormStrings.text(state.errorMessage!, 'en'),
              ),
              backgroundColor: AppColors.danger,
              action: state.submissionConflictReference == null
                  ? null
                  : SnackBarAction(
                      label: AssessmentFormStrings.text('View', 'en'),
                      onPressed: () =>
                          unawaited(cubit.openConflictingSubmission()),
                    ),
              // behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      builder: (context, state) {
        if (state.isSubmitting) {
          return AiAnalysisLoadingOverlay(uploadProgress: state.uploadProgress);
        }

        // Show report only once after the assessment is submitted in the current session
        final bool showAssessmentReport = state.isSubmitted;
        if (showAssessmentReport) {
          return AssessmentReportView(state: state);
        }

        final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
        final Duration motionDuration = disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 260);

        final bool isFirstStep = state.currentStep == 0;
        final bool canReturnToReport = isFirstStep && state.isRetesting;
        final section = state.currentStep == 0
            ? 1
            : state.currentStep <= 7
            ? 2
            : state.currentStep == 8
            ? 3
            : 4;
        final sectionName = switch (section) {
          1 => 'Hair concern',
          2 => 'Health questions',
          3 => 'Safety',
          _ => 'Photos',
        };

        return PopScope(
          canPop: !state.isRetesting && isFirstStep,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            final cubit = context.read<HairTestCubit>();
            if (!isFirstStep) {
              cubit.prevStep();
            } else if (state.isRetesting) {
              cubit.cancelRetest();
            }
          },
          child: Scaffold(
            extendBody: true,
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.background,
              surfaceTintColor: AppColors.background,
              centerTitle: true,
              automaticallyImplyLeading: false,
              title: Text(
                AssessmentFormStrings.text('Hair & Scalp Assessment', 'en'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              leading: (!isFirstStep || canReturnToReport)
                  ? IconButton(
                      icon: const Icon(LucideIcons.arrowLeft),
                      onPressed: () {
                        final cubit = context.read<HairTestCubit>();
                        if (!isFirstStep) {
                          cubit.prevStep();
                        } else {
                          cubit.cancelRetest();
                        }
                      },
                    )
                  : null,
              actions: [
                Semantics(
                  button: true,
                  label: AssessmentFormStrings.text('Save & exit', 'en'),
                  child: InkWell(
                    onTap: () async {
                      await context
                          .read<HairTestCubit>()
                          .markAssessmentSkipped();
                      if (context.mounted) {
                        if (state.isRetesting) {
                          context.read<HairTestCubit>().cancelRetest();
                        }
                        try {
                          context.go(RouteNames.mainShell);
                        } catch (_) {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          }
                        }
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Text(
                      MediaQuery.sizeOf(context).width < 360
                          ? ('en' == 'hi' ? 'सहेजें' : 'Save')
                          : AssessmentFormStrings.text('Save & exit', 'en'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
            body: Stack(
              children: [
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16).copyWith(bottom: 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Progress Bar with Smooth Tween Animation
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: 1.0 / state.totalSteps,
                            end: (state.currentStep + 1) / state.totalSteps,
                          ),
                          duration: motionDuration,
                          curve: Curves.easeOutCubic,
                          builder: (context, progress, child) {
                            final int percent = (progress * 100)
                                .clamp(0, 100)
                                .toInt();

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'en' == 'hi'
                                            ? 'भाग $section / 4 · ${AssessmentFormStrings.text(sectionName, 'en')}'
                                            : 'Section $section of 4 · $sectionName',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'en' == 'hi'
                                          ? '$percent% पूरा'
                                          : '$percent% Complete',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.secondaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  borderRadius: BorderRadius.circular(10),
                                  value: progress.clamp(0.0, 1.0),
                                  backgroundColor: AppColors.primary100,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        AppColors.primary,
                                      ),
                                  minHeight: 5,
                                ),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 10),

                        // Step Questions
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(bottom: 92),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (state.submissionConflictReference !=
                                    null) ...[
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AssessmentFormStrings.text(
                                              'An earlier assessment was sent. Your edited answers and photos were not sent. Open the report to keep them as a new draft.',
                                              'en',
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () => unawaited(
                                              context
                                                  .read<HairTestCubit>()
                                                  .openConflictingSubmission(),
                                            ),
                                            child: Text(
                                              AssessmentFormStrings.text(
                                                'View sent assessment',
                                                'en',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                _buildStepContent(context, state),
                              ],
                            ),
                          ),
                        ),

                        // Navigation Buttons with Smooth Hide/Show Motion
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildNavigationButtons(
                    context: context,
                    state: state,
                    motionDuration: motionDuration,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavigationButtons({
    required BuildContext context,
    required HairTestState state,
    required Duration motionDuration,
  }) {
    final bool showBack = state.currentStep > 0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.0),
            //  Colors.white.withValues(alpha: 0.09),
            Colors.white,
          ],
          stops: const [0.0, 0.5],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double totalWidth = constraints.maxWidth;
              const double gap = 14.0;
              final double targetBackWidth = (totalWidth - gap) / 2.2;

              return TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: showBack ? 1.0 : 0.0),
                duration: motionDuration,
                curve: Curves.easeOutCubic,
                builder: (context, animValue, child) {
                  final double currentBackWidth = targetBackWidth * animValue;
                  final double currentGap = gap * animValue;
                  final double currentContinueWidth =
                      totalWidth - currentBackWidth - currentGap;
                  final double backOpacity = animValue.clamp(0.0, 1.0);
                  final double slideOffset = -20.0 * (1.0 - animValue);
                  final isPhotoStep = state.currentStep == state.totalSteps - 1;
                  final canSubmit =
                      !isPhotoStep ||
                      (state.hasAllRequiredPhotos &&
                          state.submissionConflictReference == null);

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showBack || animValue > 0.001) ...[
                        SizedBox(
                          width: currentBackWidth,
                          height: 50,
                          child: ClipRect(
                            child: Opacity(
                              opacity: backOpacity,
                              child: Transform.translate(
                                offset: Offset(slideOffset, 0),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SizedBox(
                                    width: targetBackWidth,
                                    height: 45,
                                    child: AppButton(
                                      backgroundColor: Colors.white,
                                      text: AssessmentFormStrings.text(
                                        'Back',
                                        'en',
                                      ),
                                      variant: AppButtonVariant.outlined,
                                      width: targetBackWidth,
                                      height: 50,
                                      onPressed: () {
                                        context
                                            .read<HairTestCubit>()
                                            .prevStep();
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: currentGap),
                      ],
                      SizedBox(
                        width: currentContinueWidth,
                        child: AppButton(
                          height: 45,
                          text: AssessmentFormStrings.text(
                            state.isSubmitting
                                ? 'Submitting…'
                                : isPhotoStep
                                ? 'Submit assessment'
                                : 'Continue',
                            'en',
                          ),
                          variant: AppButtonVariant.filled,
                          width: currentContinueWidth,
                          onPressed: (state.isSubmitting || !canSubmit)
                              ? null
                              : () async {
                                  final auth = context
                                      .read<AuthCubit?>()
                                      ?.state;
                                  if (!context.mounted) return;
                                  unawaited(
                                    context.read<HairTestCubit>().nextStep(
                                      sessionToken: auth?.sessionToken,
                                      patientName: auth?.user?.name,
                                      patientAge: auth?.user?.age,
                                      patientGender: auth?.user?.gender,
                                    ),
                                  );
                                },
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(BuildContext context, HairTestState state) {
    final cubit = context.read<HairTestCubit>();

    switch (state.currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (assessmentGender(
                  context.read<AuthCubit?>()?.state.user?.gender,
                ) ==
                null)
              _buildOptionSelector(
                context,
                title: 'Gender',
                subtitle: 'Choose the option that applies to you.',
                options: const ['Male', 'Female', 'Other'],
                selected: state.selectedGender,
                language: 'en',
                onSelected: cubit.selectGender,
              ),
            if (state.selectedGender != null) ...[
              if (assessmentGender(
                    context.read<AuthCubit?>()?.state.user?.gender,
                  ) ==
                  null)
                const SizedBox(height: 18),
              _buildHairPatternSelector(state, cubit),
            ],
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildOptionSelector(
              context,
              title: 'How long have you noticed hair loss or thinning?',
              subtitle: 'Choose the closest timeframe.',
              options: const [
                'Less than 6 months',
                '6 - 12 months',
                '1 - 3 years',
                'More than 3 years',
              ],
              selected: state.duration,
              language: 'en',
              onSelected: cubit.selectDuration,
            ),
            const SizedBox(height: 18),
            _buildOptionSelector(
              context,
              title: 'Where is the thinning most noticeable?',
              subtitle: 'Choose the closest area.',
              options: assessmentAreas(state.selectedGender),
              selected: state.mainConcern,
              language: 'en',
              onSelected: cubit.selectMainConcern,
            ),
            const SizedBox(height: 18),
            _buildOptionSelector(
              context,
              title: 'Were there any recent changes around the time shedding began?',
              subtitle: 'You can choose “Prefer not to say.”',
              options: assessmentEvents(state.selectedGender),
              selected: state.recentEvents,
              language: 'en',
              onSelected: cubit.selectRecentEvents,
            ),
          ],
        );
      case 2:
        return _buildOptionSelector(
          context,
          title: 'How is your scalp feeling lately?',
          subtitle: 'Choose the closest description. You can discuss symptoms with a clinician.',
          options: const [
            'No noticeable flakes or itching',
            'Occasional flakes or itching',
            'Frequent flakes or itching',
            'Oily scalp',
            'Dry scalp',
            'Not sure',
          ],
          selected: state.dandruff,
          language: 'en',
          onSelected: cubit.selectDandruff,
        );
      case 3:
        return _buildOptionSelector(
          context,
          title: 'How would you describe your recent stress level?',
          subtitle: 'There are no right or wrong answers.',
          options: const [
            'Moderate',
            'Low / Manageable',
            'High Stress',
            'Extreme',
          ],
          selected: state.stressLevel,
          language: 'en',
          onSelected: cubit.selectStressLevel,
        );
      case 4:
        return _buildOptionSelector(
          context,
          title: 'Any digestion or gut-health concerns?',
          subtitle: 'Choose the option that best reflects your experience.',
          options: const ['No', 'Sometimes', 'Often', 'Not sure'],
          selected: state.gutHealth,
          language: 'en',
          onSelected: cubit.selectGutHealth,
        );
      case 5:
        return _buildOptionSelector(
          context,
          title: 'Is hair thinning common in your family?',
          subtitle: 'This is optional context for a future conversation with a clinician.',
          options: const ['Yes', 'No', 'Not sure'],
          selected: state.familyHistory,
          language: 'en',
          onSelected: cubit.selectFamilyHistory,
        );
      case 6:
        return _buildOptionSelector(
          context,
          title: 'Has your hair loss changed quickly recently?',
          subtitle:
              'This helps the clinician understand the timing and urgency.',
          options: const [
            'No, it has been gradual or stable',
            'Yes, it has increased quickly',
            'Not sure',
          ],
          selected: state.hairFallTrend,
          language: 'en',
          onSelected: cubit.selectHairFallTrend,
        );
      case 7:
        return _buildOptionSelector(
          context,
          title: 'Do you have scalp pain, burning, sores, or bleeding?',
          subtitle:
              'Choose the closest answer; a clinician can review any symptoms.',
          options: const [
            'No',
            'Scalp pain or burning',
            'Sores or bleeding',
            'Not sure',
          ],
          selected: state.scalpSymptoms,
          language: 'en',
          onSelected: cubit.selectScalpSymptoms,
        );
      case 8:
        return _buildMedicationSafetyStep(context, state, cubit);
      case 9:
        final bool hasNonHair = state.hasNonHairPhoto;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AssessmentFormStrings.text('Scalp photos', 'en'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              AssessmentFormStrings.text(
                'Add five clear scalp views. AI checks each photo as you add it and reviews your assessment after submission; it does not diagnose.',
                'en',
              ),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryDark,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AssessmentFormStrings.text(
                'Use good lighting and hold the camera close to your scalp. For the crown and back, ask someone to help or use a mirror.',
                'en',
              ),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryDark,
                height: 1.3,
              ),
            ),
            if (state.hasPersonMismatchPhoto) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.userX, color: Color(0xFFDC2626), size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AssessmentFormStrings.text(
                          'Please check these photos and replace any incorrect or unclear view.',
                          'en',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (hasNonHair) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.alertTriangle,
                      color: Color(0xFFDC2626),
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AssessmentFormStrings.text(
                          'One or more photos do not clearly show the scalp. Retake them for a better assessment.',
                          'en',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final width = (constraints.maxWidth - gap) / 2;
                final slots = [
                  ('Front Hairline', LucideIcons.scanFace),
                  ('Back Scalp', LucideIcons.userRound),
                  ('Left Side / Temple', LucideIcons.scanFace),
                  ('Right Side / Temple', LucideIcons.scanFace),
                  ('Crown / Top', LucideIcons.scanSearch),
                ];
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final (label, icon) in slots)
                      SizedBox(
                        width: width,
                        child: _buildPhotoUploadBox(
                          context,
                          label,
                          icon,
                          state,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: state.hasAllRequiredPhotos
                    ? const Color(0xFFF0FDF4)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: state.hasAllRequiredPhotos
                      ? const Color(0xFF86EFAC)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    state.hasAllRequiredPhotos
                        ? LucideIcons.circleCheck
                        : LucideIcons.camera,
                    size: 16,
                    color: state.hasAllRequiredPhotos
                        ? const Color(0xFF16A34A)
                        : AppColors.secondaryDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AssessmentFormStrings.text(
                        state.hasAllRequiredPhotos
                            ? 'All 5 photos added. AI checks continue in the background.'
                            : 'Add all 5 scalp views. You can add the next photo while AI checks the others.',
                        'en',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: state.hasAllRequiredPhotos
                            ? const Color(0xFF15803D)
                            : AppColors.secondaryDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildMedicationSafetyStep(
    BuildContext context,
    HairTestState state,
    HairTestCubit cubit,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AssessmentFormStrings.text('Medication & allergy safety', 'en'),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          AssessmentFormStrings.text(
            'This helps the clinic review future care suggestions. You can choose “Not sure” if you do not know.',
            'en',
          ),
          style: TextStyle(
            fontSize: 14,
            color: AppColors.secondaryDark,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        _buildOptionSelector(
          context,
          title: 'Do you have any known allergies?',
          subtitle: 'Include medicine, food, or product allergies if known.',
          options: const [
            'No known allergies',
            'Yes, I have allergies',
            'Not sure',
          ],
          selected: state.allergyStatus,
          language: 'en',
          onSelected: cubit.setAllergyStatus,
        ),
        if (state.allergyStatus == 'Yes, I have allergies') ...[
          const SizedBox(height: 4),
          AppTextFormField(
            initialValue: state.allergyDetails,
            labelText: AssessmentFormStrings.text('List known allergies', 'en'),
            hintText: AssessmentFormStrings.text(
              'Name the medicine, ingredient, or product if known',
              'en',
            ),
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            onChanged: cubit.setAllergyDetails,
            borderRadius: BorderRadius.circular(14),
            fillColor: Colors.white,
            filled: true,
          ),
        ],
        const SizedBox(height: 18),
        _buildOptionSelector(
          context,
          title: 'Are you taking any medicines or supplements?',
          subtitle: 'Include prescriptions and non-prescription products.',
          options: const ['No', 'Yes', 'Not sure'],
          selected: state.currentMedicationsStatus,
          language: 'en',
          onSelected: cubit.setCurrentMedicationsStatus,
        ),
        if (state.currentMedicationsStatus == 'Yes') ...[
          const SizedBox(height: 4),
          AppTextFormField(
            initialValue: state.currentMedications,
            labelText: AssessmentFormStrings.text(
              'Current medicines and supplements',
              'en',
            ),
            hintText: AssessmentFormStrings.text(
              'Add names and doses if you know them',
              'en',
            ),
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            onChanged: cubit.setCurrentMedications,
            borderRadius: BorderRadius.circular(14),
            fillColor: Colors.white,
            filled: true,
          ),
        ],
        const SizedBox(height: 16),
        AppTextFormField(
          initialValue: state.medicalConditions,
          labelText: AssessmentFormStrings.text(
            'Known medical conditions (optional)',
            'en',
          ),
          hintText: AssessmentFormStrings.text(
            'For example, thyroid condition, PCOS, anemia, or diabetes',
            'en',
          ),
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          onChanged: cubit.setMedicalConditions,
          borderRadius: BorderRadius.circular(14),
          fillColor: Colors.white,
          filled: true,
        ),
        const SizedBox(height: 12),
        Text(
          AssessmentFormStrings.text(
            'Your answers are shared with the clinic team for care review.',
            'en',
          ),
          style: TextStyle(
            fontSize: 11,
            color: AppColors.secondaryDark,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoUploadBox(
    BuildContext context,
    String label,
    IconData icon,
    HairTestState state,
  ) {
    final legacyLabel = switch (label) {
      'Left Side / Temple' => 'Side Profile / Temples',
      'Back Scalp' => 'Back / Vertex',
      _ => null,
    };
    final photoPath =
        state.getPhoto(label) ??
        (legacyLabel == null ? null : state.getPhoto(legacyLabel));
    final previewPath =
        state.optimizedPhotos[label] ??
        (legacyLabel == null ? null : state.optimizedPhotos[legacyLabel]) ??
        photoPath;
    final hasPhoto = photoPath != null && photoPath.isNotEmpty;
    final uploadStatus = state.photoUploads[label];
    final isActivePhoto = uploadStatus != null;
    final analysis =
        state.getAnalysis(label) ??
        (legacyLabel == null ? null : state.getAnalysis(legacyLabel));

    Color borderColor = AppColors.primary100;
    if (hasPhoto && analysis != null) {
      if (analysis.isHair) {
        borderColor = const Color(0xFF86EFAC);
      } else if (analysis.isPersonMismatch || analysis.isNotHair) {
        borderColor = const Color(0xFFFCA5A5);
      } else if (analysis.isLowClarity) {
        borderColor = const Color(0xFFFCD34D);
      }
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showPhotoSourceBottomSheet(context, label),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 156,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasPhoto)
                  previewPath!.startsWith('http://') ||
                          previewPath.startsWith('https://')
                      ? CustomCachedImage(
                          imageUrl: previewPath,
                          fit: BoxFit.cover,
                        )
                      : Image.file(
                          File(previewPath),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Center(
                            child: Icon(
                              icon,
                              size: 28,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                else
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 25, color: AppColors.primary),
                      const SizedBox(height: 9),
                      Text(
                        AssessmentFormStrings.text(label, 'en'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AssessmentFormStrings.text('Tap to add photo', 'en'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryDark,
                        ),
                      ),
                    ],
                  ),
                if (hasPhoto || isActivePhoto) ...[
                  if (hasPhoto &&
                      (isActivePhoto ||
                          analysis == null ||
                          analysis.isAnalyzing ||
                          (!analysis.isHair &&
                              analysis.status !=
                                  HairDetectionStatus.awaitingAssessment)))
                    Positioned.fill(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        color:
                            (isActivePhoto ||
                                analysis == null ||
                                analysis.isAnalyzing)
                            ? const Color(0x660F172A)
                            : const Color(0x4D0F172A),
                      ),
                    ),
                  if (hasPhoto)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _photoOverlayPill(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 11, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              AssessmentFormStrings.text(label, 'en'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (isActivePhoto ||
                      (hasPhoto && (analysis == null || analysis.isAnalyzing)))
                    Positioned(
                      top: 8,
                      bottom: 8,
                      left: 8,
                      right: 8,
                      child: Center(
                        child: _buildPhotoProgressBadge(
                          uploadStatus ??
                              const HairPhotoUploadStatus(
                                stage: HairPhotoUploadStage.checking,
                              ),
                        ),
                      ),
                    )
                  else if (hasPhoto && analysis?.isHair == true)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: _buildConfirmedCheckBadge(),
                    )
                  else if (hasPhoto)
                    Positioned(
                      top: 8,
                      bottom: 8,
                      left: 8,
                      right: 8,
                      child: Center(
                        child: _buildDetectionBadge(context, label, analysis),
                      ),
                    ),
                  if (hasPhoto)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: _photoOverlayPill(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.camera,
                              size: 11,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AssessmentFormStrings.text('Change', 'en'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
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
    );
  }

  Widget _photoOverlayPill(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.62),
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );

  Widget _buildConfirmedCheckBadge() {
    return Semantics(
      container: true,
      label: AssessmentFormStrings.text('Scalp confirmed', 'en'),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.65, end: 1.0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF16A34A),
            shape: BoxShape.circle,
            //  border: Border.all(color: Colors.white, width: 1.75),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(LucideIcons.check, size: 15, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildPhotoProgressBadge(HairPhotoUploadStatus status) {
    final stage = status.stage;
    final progress = status.progress;
    final (title, detail, stageIcon) = switch (stage) {
      HairPhotoUploadStage.selecting => (
        'Opening picker',
        'Choose a scalp photo',
        LucideIcons.image,
      ),
      HairPhotoUploadStage.queued => (
        'In queue',
        'Starting automatically',
        LucideIcons.clock,
      ),
      HairPhotoUploadStage.preparing => (
        'Compressing',
        'Optimizing to WebP…',
        LucideIcons.image,
      ),
      HairPhotoUploadStage.uploading => (
        'Uploading',
        'Securing scalp photo…',
        LucideIcons.uploadCloud,
      ),
      HairPhotoUploadStage.checking => (
        'AI verifying',
        'Checking scalp clarity…',
        LucideIcons.sparkles,
      ),
    };
    final percent = progress == null ? null : (progress * 100).round();
    final isDeterminate =
        stage == HairPhotoUploadStage.uploading && progress != null;

    return Semantics(
      liveRegion: true,
      label: percent == null ? title : '$title, $percent percent',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(maxWidth: 168),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xD90F172A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1.0,
                      strokeWidth: 4,
                      color: Colors.white24,
                    ),
                  ),
                  if (isDeterminate)
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: progress.clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedValue, _) {
                        return SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: animatedValue,
                            strokeWidth: 4,
                            strokeCap: StrokeCap.round,
                            color: const Color(0xFF2DD4BF),
                            semanticsLabel: 'Photo upload progress',
                            semanticsValue: '$percent%',
                          ),
                        );
                      },
                    )
                  else
                    const SizedBox.expand(
                      child: CircularProgressIndicator(
                        strokeWidth: 4,
                        strokeCap: StrokeCap.round,
                        color: Color(0xFF2DD4BF),
                      ),
                    ),
                  if (isDeterminate && percent != null)
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  else
                    Icon(stageIcon, size: 15, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Column(
                key: ValueKey(stage),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetectionBadge(
    BuildContext context,
    String label,
    HairPhotoAnalysis? analysis,
  ) {
    const language = 'en';
    if (analysis == null || analysis.isAnalyzing) {
      return _statusPill(
        const SizedBox.square(
          dimension: 10,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: Colors.white,
          ),
        ),
        AssessmentFormStrings.text('Checking', language),
        const Color(0xFF374151),
      );
    }
    if (analysis.status == HairDetectionStatus.awaitingAssessment) {
      return _statusPill(
        const Icon(LucideIcons.sparkles, size: 11, color: Colors.white),
        AssessmentFormStrings.text('AI review on submit', language),
        const Color(0xFF4B5563),
      );
    }
    if (analysis.isHair) {
      return _statusPill(
        const Icon(LucideIcons.check, size: 11, color: Colors.white),
        AssessmentFormStrings.text('Scalp confirmed', language),
        const Color(0xFF15803D),
      );
    }
    if (analysis.isPersonMismatch) {
      return Material(
        color: const Color(0xFFDC2626),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => context.read<HairTestCubit>().retryPhotoAnalysis(label),
          borderRadius: BorderRadius.circular(20),
          child: _statusPill(
            const Icon(LucideIcons.userX, size: 11, color: Colors.white),
            AssessmentFormStrings.text('Review photo', language),
            const Color(0xFFDC2626),
          ),
        ),
      );
    }
    if (analysis.isNotHair) {
      return Material(
        color: const Color(0xFFB91C1C),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _showPhotoSourceBottomSheet(context, label),
          borderRadius: BorderRadius.circular(20),
          child: _statusPill(
            const Icon(LucideIcons.refreshCw, size: 11, color: Colors.white),
            AssessmentFormStrings.text('Try another photo', language),
            const Color(0xFFB91C1C),
          ),
        ),
      );
    }
    if (analysis.isVerificationUnavailable) {
      return Material(
        color: const Color(0xFF4B5563),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => context.read<HairTestCubit>().retryPhotoAnalysis(label),
          borderRadius: BorderRadius.circular(20),
          child: _statusPill(
            const Icon(LucideIcons.refreshCw, size: 10, color: Colors.white),
            AssessmentFormStrings.text('Retry AI check', language),
            const Color.fromARGB(255, 217, 97, 23),
          ),
        ),
      );
    }
    return _statusPill(
      const Icon(LucideIcons.refreshCw, size: 11, color: Colors.white),
      AssessmentFormStrings.text('Retake: clearer photo', language),
      const Color(0xFFB45309),
    );
  }

  Widget _statusPill(Widget icon, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );

  void _showPhotoSourceBottomSheet(BuildContext context, String label) {
    final cubit = context.read<HairTestCubit>();
    final bool hasExistingPhoto = cubit.state.hasPhoto(label);
    final language = 'en';
    final displayLabel = AssessmentFormStrings.text(label, language);

    PhotoSourceBottomSheet.show(
      context,
      title: AssessmentFormStrings.text('Upload Photo', language),
      subtitle: language == 'hi'
          ? '$displayLabel के लिए फ़ोटो चुनें'
          : 'Select image source for $label',
      cameraTitle: AssessmentFormStrings.text('Take Photo', language),
      cameraSubtitle: AssessmentFormStrings.text(
        'Open camera to capture your scalp',
        language,
      ),
      galleryTitle: AssessmentFormStrings.text('Choose from Gallery', language),
      gallerySubtitle: AssessmentFormStrings.text(
        'Select an existing photo from library',
        language,
      ),
      removeTitle: AssessmentFormStrings.text('Remove Photo', language),
      removeSubtitle: language == 'hi'
          ? '$displayLabel की फ़ोटो हटाएँ'
          : 'Clear current photo for $label',
      hasExistingPhoto: hasExistingPhoto,
      onSelectSource: (source) => cubit.pickPhoto(label: label, source: source),
      onRemovePhoto: () => _confirmRemoveAssessmentPhoto(context, label, cubit),
    );
  }

  Future<void> _confirmRemoveAssessmentPhoto(
    BuildContext context,
    String label,
    HairTestCubit cubit,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'en' == 'hi'
                    ? '${AssessmentFormStrings.text(label, 'hi')} की फ़ोटो हटाएँ?'
                    : 'Remove $label photo?',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AssessmentFormStrings.text(
                  'This clears the photo from your saved assessment draft. You can choose another photo before submitting.',
                  'en',
                ),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: AppColors.secondaryDark,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: AssessmentFormStrings.text('Keep photo', 'en'),
                      variant: AppButtonVariant.outlined,
                      onPressed: () => Navigator.pop(sheetContext, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: AssessmentFormStrings.text('Remove photo', 'en'),
                      variant: AppButtonVariant.filled,
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) cubit.removePhoto(label);
  }

  Widget _buildOptionSelector(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<String> options,
    required String? selected,
    required Function(String) onSelected,
    required String language,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AssessmentFormStrings.text(title, language),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AssessmentFormStrings.text(subtitle, language),
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.secondaryDark,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),
        ...options.map((opt) {
          final isSelected = selected == opt;
          final optionLabel = AssessmentFormStrings.text(opt, language);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              button: true,
              selected: isSelected,
              label:
                  '${AssessmentFormStrings.text(title, language)}: $optionLabel',
              child: InkWell(
                excludeFromSemantics: true,
                onTap: () => onSelected(opt),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, AppMotion.entrance),
                  curve: AppMotion.easeOut,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border(
                      left: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                        width: isSelected ? 3 : 1.2,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: 2,
                          ),
                          color: isSelected
                              ? AppColors.primary
                              : Colors.transparent,
                        ),
                        child: isSelected
                            ? const Icon(
                                LucideIcons.check,
                                color: Colors.white,
                                size: 14,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          optionLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildHairPatternSelector(HairTestState state, HairTestCubit cubit) {
    final stages = assessmentPatterns(state.selectedGender);
    final mainCount =
        state.selectedGender == 'Female' || state.selectedGender == 'Male'
        ? 7
        : stages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AssessmentFormStrings.text(
            'Which image looks closest to what you have noticed?',
            'en',
          ),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AssessmentFormStrings.text(
            'Choose the closest example. These illustrations are for guidance only and do not determine a diagnosis.',
            'en',
          ),
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondaryDark,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 12) / 2;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final (label, imageAsset) in stages.take(mainCount))
                      _buildHairPatternCard(
                        label: AssessmentFormStrings.text(label, 'en'),
                        imageAsset: imageAsset,
                        selected:
                            state.primaryConcern == label ||
                            state.stage == label,
                        width: cardWidth,
                        onTap: () => cubit.selectPrimaryConcern(label),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  AssessmentFormStrings.text('Other concerns', 'en'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final (label, imageAsset) in stages.skip(mainCount))
                      _buildHairPatternCard(
                        label: AssessmentFormStrings.text(label, 'en'),
                        imageAsset: imageAsset,
                        selected:
                            state.primaryConcern == label ||
                            state.stage == label,
                        width: cardWidth,
                        onTap: () => cubit.selectPrimaryConcern(label),
                      ),
                    _buildNotSureCard(
                      language: 'en',
                      selected: state.primaryConcern == 'Not sure',
                      onTap: () => cubit.selectPrimaryConcern('Not sure'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildHairPatternCard({
    required String label,
    required String imageAsset,
    required bool selected,
    required double width,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: width,
        height: 142,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  left: BorderSide(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: selected ? 3 : 1,
                  ),
                ),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 84,
                    height: 78,
                    child: Image.asset(
                      imageAsset,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? AppColors.primary
                          : AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotSureCard({
    required String language,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: AssessmentFormStrings.text('Not sure', language),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary5 : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    selected ? LucideIcons.circleCheck : LucideIcons.circleHelp,
                    size: 19,
                    color: selected
                        ? AppColors.primary
                        : AppColors.secondaryDark,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AssessmentFormStrings.text('Not sure', language),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? AppColors.primary
                          : AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
