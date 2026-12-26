import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../../care/domain/models/care_models.dart';
import '../../../care/presentation/viewmodels/care_cubit.dart';
import '../../../shop/data/models/product_model.dart';
import '../../../shop/presentation/viewmodels/cart_cubit.dart';
import '../../data/services/assessment_pdf_generator.dart';
import '../../domain/models/ai_assessment_model.dart';
import '../localization/assessment_translations.dart';
import '../viewmodels/hair_test_cubit.dart';
import '../viewmodels/hair_test_state.dart';
import '../widgets/ai_assessment_cards.dart';
import '../widgets/assessment_lifestyle_summary_card.dart';
import '../widgets/assessment_overview_card.dart';
import '../widgets/assessment_product_usage_reminders.dart';
import '../widgets/assessment_recommendation_card.dart';
import '../widgets/doctor_clinical_care_plan_card.dart';
import '../widgets/doctor_clinical_documents_card.dart';
import '../widgets/doctor_consultation_action_card.dart';
import '../widgets/expert_review_notice_card.dart';
import '../widgets/scalp_photos_gallery_card.dart';

/// The Clinical Assessment Report View displaying the patient's hair test diagnosis,
/// verified doctor reports, uploaded scalp photos, personalized recommended products,
/// and in-clinic doctor consultation options.
class AssessmentReportView extends StatefulWidget {
  final HairTestState state;

  const AssessmentReportView({super.key, required this.state});

  @override
  State<AssessmentReportView> createState() => _AssessmentReportViewState();
}

class _AssessmentReportViewState extends State<AssessmentReportView> {
  late bool _isRequestingAi;
  bool _isAddingRoutine = false;
  bool _isGeneratingPdf = false;
  static const AssessmentLanguage _currentLanguage = AssessmentLanguage.english;
  int _selectedAiTab = 0;
  final GlobalKey _viewportKey = GlobalKey();
  final GlobalKey _tabsKey = GlobalKey();
  late final ScrollController _scrollController;
  bool _showStickyTabs = false;

  @override
  void didUpdateWidget(covariant AssessmentReportView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.aiAssessment?.nextStepType == 'doctor_appointment') {
      _selectedAiTab = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _isRequestingAi =
        widget.state.aiAssessment == null &&
        widget.state.referenceNo?.isNotEmpty == true &&
        widget.state.aiAssessmentStatus != 'failed';
    if (_isRequestingAi) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final cubit = context.read<HairTestCubit?>();
        if (cubit != null && cubit.state.aiAssessment == null) {
          await cubit.refreshAiAssessmentStatus();
        }
        if (mounted) setState(() => _isRequestingAi = false);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _retryAiAssessment() async {
    if (_isRequestingAi) return;
    setState(() => _isRequestingAi = true);
    try {
      await context.read<HairTestCubit?>()?.fetchAiAssessment(
        forceRefresh: true,
      );
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          AssessmentTranslations.text(
            'Could not retry the AI assessment. Please try again.',
            _currentLanguage,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRequestingAi = false);
    }
  }

  Future<void> _checkAiAssessmentStatus() async {
    if (_isRequestingAi) return;
    setState(() => _isRequestingAi = true);
    try {
      await context.read<HairTestCubit?>()?.refreshAiAssessmentStatus();
    } finally {
      if (mounted) setState(() => _isRequestingAi = false);
    }
  }

  Future<void> _exportAssessmentPdf(
    HairTestState state, {
    required bool share,
  }) async {
    if (_isGeneratingPdf) return;
    setState(() => _isGeneratingPdf = true);
    try {
      if (share) {
        await AssessmentPdfGenerator.sharePdf(state);
      } else {
        await AssessmentPdfGenerator.downloadOrPrint(state);
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          'Could not generate the assessment PDF. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  Future<void> _contactDoctorOnWhatsApp([HairTestState? stateOverride]) async {
    final state = stateOverride ?? widget.state;
    final aiAssessment = state.aiAssessment;
    final authUser = context.read<AuthCubit?>()?.state.user;
    final patientId = (state.patientId?.trim().isNotEmpty == true)
        ? state.patientId!.trim()
        : (aiAssessment?.patientCode?.trim().isNotEmpty == true
              ? aiAssessment!.patientCode!.trim()
              : (aiAssessment?.patientId?.trim().isNotEmpty == true
                    ? aiAssessment!.patientId!.trim()
                    : (authUser?.patientId.trim().isNotEmpty == true
                          ? authUser!.patientId.trim()
                          : (state.referenceNo ?? 'Patient'))));
    final patientName = state.name.trim().isNotEmpty
        ? state.name.trim()
        : 'Patient';
    final stage =
        aiAssessment?.isAvailable == true &&
            aiAssessment!.stageClassification.isNotEmpty
        ? aiAssessment.stageClassification
        : state.stage;
    final score = aiAssessment?.isAvailable == true
        ? aiAssessment!.scalpHealthScore
        : null;
    final concern = state.primaryConcern?.trim().isNotEmpty == true
        ? state.primaryConcern!.trim()
        : null;

    final success = await WhatsAppLauncher.launchAssessmentGuidance(
      patientName: patientName,
      patientId: patientId,
      referenceNo: state.referenceNo ?? 'N/A',
      stage: stage,
      scalpScore: score,
      concern: concern,
      phoneNumber: '918058056789',
    );

    if (!success && mounted) {
      AppToast.showError(
        context,
        AssessmentTranslations.text(
          'Could not open WhatsApp. Please try again.',
          _currentLanguage,
        ),
      );
    }
  }

  Future<void> _requestDoctorReviewOnWhatsApp(HairTestState state) async {
    final user = context.read<AuthCubit?>()?.state.user;
    final patientDatabaseId = user?.id.trim() ?? '';
    final patientCode = state.patientId?.trim().isNotEmpty == true
        ? state.patientId!.trim()
        : user?.patientId.trim() ?? '';
    final referenceNo = state.referenceNo?.trim() ?? '';
    if (patientDatabaseId.isEmpty ||
        patientCode.isEmpty ||
        referenceNo.isEmpty) {
      AppToast.showError(
        context,
        AssessmentTranslations.text(
          'Assessment details are not ready yet. Please try again shortly.',
          _currentLanguage,
        ),
      );
      return;
    }

    final launched = await WhatsAppLauncher.launchAssessmentReviewRequest(
      patientDatabaseId: patientDatabaseId,
      patientCode: patientCode,
      referenceNo: referenceNo,
    );
    if (!launched && mounted) {
      AppToast.showError(
        context,
        AssessmentTranslations.text(
          'Could not open WhatsApp. Please try again.',
          _currentLanguage,
        ),
      );
    }
  }

  Future<void> _saveAssessmentRoutine(
    BuildContext context,
    List<AiRegimenStep> routineSteps,
  ) async {
    if (routineSteps.isEmpty) {
      context.push(RouteNames.routine);
      return;
    }
    final careCubit = context.read<CareCubit?>();
    if (careCubit == null) {
      context.push(RouteNames.routine);
      return;
    }

    setState(() => _isAddingRoutine = true);
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      final tasks = routineSteps
          .map(
            (step) => RoutineTask(
              id: 'assessment_plan_${now}_${step.step.replaceAll(' ', '_')}',
              title: 'Assessment plan · ${step.step}',
              subtitle: step.instruction,
              category: 'Daily care',
              timeOfDay: step.step,
              createdBy: 'ai_assessment',
            ),
          )
          .toList();
      await careCubit.addMultipleRoutineTasks(tasks);
    } catch (_) {
      if (context.mounted) {
        AppToast.showError(
          context,
          AssessmentTranslations.text(
            'Could not add routine tasks right now. Please try again.',
            _currentLanguage,
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _isAddingRoutine = false);
    }
    if (!context.mounted) return;
    context.push(RouteNames.routine);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HairTestCubit, HairTestState>(
      builder: (context, dynamicState) {
        final state = dynamicState.isCompleted || dynamicState.isSubmitted
            ? dynamicState
            : widget.state;
        final screenWidth = MediaQuery.sizeOf(context).width;
        final horizontalPadding = (screenWidth * 0.045)
            .clamp(16.0, 28.0)
            .toDouble();

        final aiAssessment = state.aiAssessment;
        final displayAiAssessment = aiAssessment;
        final recommendedProducts =
            aiAssessment?.availableProducts
                .map(ProductItem.fromJson)
                .toList() ??
            const <ProductItem>[];

        final isReviewed = state.assessmentStatus == 'reviewed';
        final isUnderReview = state.assessmentStatus == 'under_review';
        final aiUnavailable = aiAssessment == null || !aiAssessment.isAvailable;
        final aiPending =
            state.aiAssessmentStatus == 'queued' ||
            state.aiAssessmentStatus == 'processing';
        final hasAi = !aiUnavailable;
        final bool isCritical =
            !aiUnavailable &&
            (aiAssessment.isCritical ||
                state.aiAssessment?.nextStepType == 'doctor_appointment');
        final bool aiRecommendsDoctor =
            isCritical ||
            state.aiAssessment?.nextStepType == 'doctor_appointment';
        final List<AiRegimenStep> careRoutineSteps =
            displayAiAssessment?.isAvailable == true
            ? displayAiAssessment!.recommendedRegimen.dailySteps
            : const <AiRegimenStep>[];

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            centerTitle: false,
            leading: IconButton(
              icon: const Icon(
                LucideIcons.arrowLeft,
                color: AppColors.primaryDark,
              ),
              onPressed: () {
                final cubit = context.read<HairTestCubit>();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  context.go(RouteNames.mainShell);
                }
                Future.microtask(cubit.dismissReport);
              },
            ),
            title: Text(
              AssessmentTranslations.t(
                'assessment_report_title',
                _currentLanguage,
              ),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            actions: [
              // Share icon button in AppBar
              IconButton(
                tooltip: 'Share Assessment',
                icon: const Icon(
                  LucideIcons.share2,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
                onPressed: _isGeneratingPdf
                    ? null
                    : () => _exportAssessmentPdf(state, share: true),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                final cubit = context.read<HairTestCubit?>();
                await Future.wait([
                  cubit?.refreshClinicalReports(force: true) ?? Future.value(),
                  cubit?.refreshAiAssessmentStatus(force: true) ??
                      Future.value(),
                ]);
              },
              child: Stack(
                key: _viewportKey,
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      final tabsBox =
                          _tabsKey.currentContext?.findRenderObject()
                              as RenderBox?;
                      final viewportBox =
                          _viewportKey.currentContext?.findRenderObject()
                              as RenderBox?;
                      if (tabsBox != null &&
                          tabsBox.hasSize &&
                          viewportBox != null &&
                          viewportBox.hasSize) {
                        final offset = tabsBox.localToGlobal(
                          Offset.zero,
                          ancestor: viewportBox,
                        );
                        final shouldShow = offset.dy <= 0;
                        if (shouldShow != _showStickyTabs) {
                          setState(() => _showStickyTabs = shouldShow);
                        }
                      }
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(0, 12, 0, 32),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 880),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Expert Clinical Review Status Notice Card
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                ),
                                child: ExpertReviewNoticeCard(
                                  state: state,
                                  isReviewed: isReviewed,
                                  isUnderReview: isUnderReview,
                                  language: _currentLanguage,
                                  layout: ExpertReviewCardLayout.detailed,
                                  showProgress: true,
                                  showReviewer: true,
                                  secondaryActionLabel:
                                      AssessmentTranslations.t(
                                        'review_action_request',
                                        _currentLanguage,
                                      ),
                                  onSecondaryPressed:
                                      !isReviewed &&
                                          (aiUnavailable ||
                                              aiAssessment.requiresClinician ||
                                              isUnderReview ||
                                              state.isSubmitting)
                                      ? () => _requestDoctorReviewOnWhatsApp(
                                          state,
                                        )
                                      : null,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // 2. Main Diagnosis Overview Card
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                ),
                                child: AssessmentOverviewCard(
                                  state: state,
                                  language: _currentLanguage,
                                ),
                              ),

                              // Clinician fallback banner if AI is not available
                              if (aiPending) ...[
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    horizontalPadding,
                                    16,
                                    horizontalPadding,
                                    0,
                                  ),
                                  child: Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _currentLanguage ==
                                                    AssessmentLanguage.hindi
                                                ? 'आपका आकलन सुरक्षित है। AI विश्लेषण चल रहा है।'
                                                : 'Your assessment is saved. AI analysis is in progress.',
                                          ),
                                          TextButton(
                                            onPressed: _isRequestingAi
                                                ? null
                                                : () =>
                                                      _checkAiAssessmentStatus(),
                                            child: Text(
                                              _currentLanguage ==
                                                      AssessmentLanguage.hindi
                                                  ? 'स्थिति देखें'
                                                  : 'Check status',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (aiUnavailable && !aiPending) ...[
                                const SizedBox(height: 16),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: const Color(0xFFBFDBFE),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              LucideIcons.stethoscope,
                                              color: Color(0xFF1D4ED8),
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                AssessmentTranslations.text(
                                                  'The Assistant cannot safely prepare guidance for this assessment. Please contact the clinic for your next step.',
                                                  _currentLanguage,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  height: 1.45,
                                                  color: Color(0xFF1E3A8A),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (!isCritical) ...[
                                          const SizedBox(height: 10),
                                          AppButton(
                                            height: 45,
                                            width: 180,
                                            textStyle: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            onPressed: () =>
                                                _contactDoctorOnWhatsApp(state),
                                            icon: Icon(
                                              LucideIcons.messageCircle,
                                              color: Colors.white,
                                              size: 15,
                                            ),
                                            text: AssessmentTranslations.text(
                                              'Contact the clinic',
                                              _currentLanguage,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],

                              // 3. AI Clinical Trichology & Recommendations
                              if (state.aiAssessment != null &&
                                  state.aiAssessment!.isAvailable) ...[
                                const SizedBox(height: 16),
                                AiAssessmentCards(
                                  aiAssessment: displayAiAssessment!,
                                  assessmentReferenceNo: state.referenceNo,
                                  language: _currentLanguage,
                                  horizontalPadding: horizontalPadding,
                                  tabsKey: _tabsKey,
                                  selectedTab: _selectedAiTab,
                                  onTabChanged: (tab) =>
                                      setState(() => _selectedAiTab = tab),
                                  onRefresh: _retryAiAssessment,
                                  isRefreshing: _isRequestingAi,
                                  onGenerateDietPlan: () async {
                                    await context
                                        .read<HairTestCubit>()
                                        .generatePersonalizedDietPlan();
                                  },
                                  isGeneratingDietPlan:
                                      state.isGeneratingDietPlan,
                                  dietPlanError: state.dietPlanError,
                                  onGenerateRoutine: () async {
                                    await context
                                        .read<HairTestCubit>()
                                        .generatePersonalizedRoutine();
                                  },
                                  isGeneratingRoutine:
                                      state.isGeneratingRoutine,
                                  routineError: state.routineError,
                                ),
                                if (displayAiAssessment
                                    .visualObservations
                                    .findings
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPadding,
                                    ),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: const Color(0xFFFDE68A),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                LucideIcons.scanEye,
                                                color: Color(0xFFB45309),
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  displayAiAssessment
                                                          .visualObservations
                                                          .hasUnreportedFindings
                                                      ? 'Spotted in Your Photos (Not in Questionnaire)'
                                                      : 'Visual Observations From Your Photos',
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFF92400E),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (displayAiAssessment
                                              .visualObservations
                                              .summary
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              displayAiAssessment
                                                  .visualObservations
                                                  .summary,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                height: 1.4,
                                                color: Color(0xFF78350F),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          ...displayAiAssessment
                                              .visualObservations
                                              .findings
                                              .map(
                                                (finding) => Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 8,
                                                      ),
                                                  child: Container(
                                                    width: double.infinity,
                                                    padding:
                                                        const EdgeInsets.all(
                                                          10,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      border: Border.all(
                                                        color: const Color(
                                                          0xFFFEF3C7,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Text(
                                                              finding.area,
                                                              style:
                                                                  const TextStyle(
                                                                    fontSize:
                                                                        12.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: AppColors
                                                                        .primaryDark,
                                                                  ),
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            if (finding
                                                                .notInQuestionnaire)
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          2,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  color: const Color(
                                                                    0xFFFEF3C7,
                                                                  ),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        999,
                                                                      ),
                                                                ),
                                                                child: const Text(
                                                                  'Unreported',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        9.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: Color(
                                                                      0xFF92400E,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                        const SizedBox(height: 3),
                                                        Text(
                                                          finding.observation,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 12,
                                                                height: 1.35,
                                                                color: AppColors
                                                                    .primaryDark,
                                                              ),
                                                        ),
                                                        if (finding
                                                            .note
                                                            .isNotEmpty) ...[
                                                          const SizedBox(
                                                            height: 3,
                                                          ),
                                                          Text(
                                                            finding.note,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: AppColors
                                                                      .primary,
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
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: AssessmentRecommendationCard(
                                    state: state,
                                    aiAssessment: displayAiAssessment,
                                    language: _currentLanguage,
                                    recommendedProducts: recommendedProducts,
                                    onConnectWhatsApp: () =>
                                        _contactDoctorOnWhatsApp(state),
                                    onAddToCart: (product) {
                                      final cartCubit = context
                                          .read<CartCubit?>();
                                      if (cartCubit != null) {
                                        if (product.supplyPlans.isEmpty) {
                                          context.push(
                                            RouteNames.productPath(product.id),
                                          );
                                          return;
                                        }
                                        final plan = product.supplyPlans.first;
                                        cartCubit.addProduct(
                                          product: product,
                                          plan: plan,
                                          quantity: 1,
                                        );
                                        if (context.mounted) {
                                          AppToast.showSuccess(
                                            context,
                                            '${product.name} added to cart',
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: AssessmentProductUsageRemindersCard(
                                    aiAssessment: displayAiAssessment,
                                    recommendedProducts: recommendedProducts,
                                    language: _currentLanguage,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const SizedBox(height: 14),
                                // This local PDF is an AI summary, not a signed
                                // clinical document.
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0FDFA),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0xFF99F6E4),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF0F766E),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            LucideIcons.fileText,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Assessment Summary (PDF)',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF134E4A),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _currentLanguage ==
                                                        AssessmentLanguage.hindi
                                                    ? 'आपके रिकॉर्ड के लिए AI सारांश। यह हस्ताक्षरित क्लिनिकल रिपोर्ट नहीं है।'
                                                    : 'AI-generated summary for your records. Not a signed clinical report.',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF0F766E),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        AppButton(
                                          height: 34,
                                          text: 'PDF',
                                          isLoading: _isGeneratingPdf,
                                          icon: const Icon(
                                            LucideIcons.download,
                                            size: 13,
                                            color: Color(0xFF0F766E),
                                          ),
                                          variant: AppButtonVariant.outlined,
                                          foregroundColor: const Color(
                                            0xFF0F766E,
                                          ),
                                          borderColor: const Color(0xFF0F766E),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          onPressed: () => _exportAssessmentPdf(
                                            state,
                                            share: false,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ] else if (state.referenceNo != null &&
                                  state.referenceNo!.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary.withValues(
                                              alpha: 0.1,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            LucideIcons.sparkles,
                                            color: AppColors.primary,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Assessment Analysis',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              SizedBox(height: 2),
                                              Text(
                                                'AI screening summary, possible factors, and daily care ideas.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _isRequestingAi
                                            ? const SizedBox(
                                                width: 24,
                                                height: 24,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: AppColors.primary,
                                                    ),
                                              )
                                            : AppButton(
                                                onPressed:
                                                    state.aiAssessmentStatus ==
                                                            'failed' ||
                                                        state.aiAssessmentStatus ==
                                                            'unavailable'
                                                    ? _retryAiAssessment
                                                    : _checkAiAssessmentStatus,
                                                height: 45,
                                                child: Text(
                                                  state.aiAssessmentStatus ==
                                                              'failed' ||
                                                          state.aiAssessmentStatus ==
                                                              'unavailable'
                                                      ? 'Try again'
                                                      : 'Check status',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],

                              // 4. Doctor's Prescribed Regimen (if reviewed by doctor)
                              if (state.doctorCarePlan != null) ...[
                                const SizedBox(height: 20),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: DoctorClinicalCarePlanCard(
                                    carePlan: state.doctorCarePlan!,
                                    language: _currentLanguage,
                                  ),
                                ),
                              ],

                              // 5. Doctor's Clinical Reports Section (if available)
                              if (state.clinicalReports.isNotEmpty) ...[
                                const SizedBox(height: 20),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: DoctorClinicalDocumentsCard(
                                    reports: state.clinicalReports,
                                    language: _currentLanguage,
                                  ),
                                ),
                              ],

                              // 6. Prominently & Elegantly Displayed Scalp Photos with Zoom
                              const SizedBox(height: 20),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                ),
                                child: ScalpPhotosGalleryCard(
                                  state: state,
                                  aiAssessment: state.aiAssessment,
                                  language: _currentLanguage,
                                ),
                              ),

                              // Clinician consultation suggestion if recommended
                              if (aiRecommendsDoctor &&
                                  (state.aiAssessment == null ||
                                      !state.aiAssessment!.isAvailable)) ...[
                                const SizedBox(height: 20),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: DoctorConsultationActionCard(
                                    isHero: true,
                                    reason: state.aiAssessment?.nextStepReason,
                                    language: _currentLanguage,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 20),

                              // 7. What You Shared & Disclaimer
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                ),
                                child: AssessmentLifestyleSummaryCard(
                                  state: state,
                                  language: _currentLanguage,
                                ),
                              ),

                              // 8. Next steps & routine setup
                              if (!isCritical) ...[
                                const SizedBox(height: 16),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.primary100,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AssessmentTranslations.t(
                                            'your_next_steps',
                                            _currentLanguage,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                        // const SizedBox(height: 6),
                                        Text(
                                          careRoutineSteps.isNotEmpty
                                              ? AssessmentTranslations.t(
                                                  'next_steps_desc',
                                                  _currentLanguage,
                                                )
                                              : AssessmentTranslations.t(
                                                  'track_daily_care_desc',
                                                  _currentLanguage,
                                                ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            height: 1.4,
                                            color: AppColors.secondaryDark,
                                          ),
                                        ),
                                        if (careRoutineSteps.isNotEmpty) ...[
                                          const SizedBox(height: 16),
                                          for (final step
                                              in careRoutineSteps.take(3))
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 10,
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 55,
                                                    height: 24,
                                                    alignment: Alignment.center,
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: AppColors
                                                              .primary5,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    child: Text(
                                                      step.step,
                                                      style: const TextStyle(
                                                        color:
                                                            AppColors.primary,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Text(
                                                      step.instruction,
                                                      style: const TextStyle(
                                                        color: AppColors
                                                            .primaryDark,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                        const SizedBox(height: 16),
                                        AppButton(
                                          height: 45,
                                          text: careRoutineSteps.isNotEmpty
                                              ? (_isAddingRoutine
                                                    ? AssessmentTranslations.t(
                                                        'adding_routine',
                                                        _currentLanguage,
                                                      )
                                                    : AssessmentTranslations.t(
                                                        'add_care_plan_to_routine',
                                                        _currentLanguage,
                                                      ))
                                              : AssessmentTranslations.t(
                                                  'open_routine_tracker',
                                                  _currentLanguage,
                                                ),
                                          variant: AppButtonVariant.filled,
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                          onPressed: _isAddingRoutine
                                              ? null
                                              : () => _saveAssessmentRoutine(
                                                  context,
                                                  careRoutineSteps,
                                                ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              flex: 3,
                                              child: TextButton(
                                                onPressed: () => context.push(
                                                  RouteNames.reminders,
                                                ),
                                                child: Text(
                                                  AssessmentTranslations.text(
                                                    'Set a reminder',
                                                    _currentLanguage,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 4,
                                              child: TextButton(
                                                onPressed: () => context.push(
                                                  RouteNames.progress,
                                                  extra: true,
                                                ),
                                                child: Text(
                                                  AssessmentTranslations.text(
                                                    'Add progress photo',
                                                    _currentLanguage,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 16),

                              // 9. Return to Home
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                ),
                                child: AppButton(
                                  height: 48,
                                  text: AssessmentTranslations.t(
                                    'done',
                                    _currentLanguage,
                                  ),
                                  variant: AppButtonVariant.outlined,
                                  width: double.infinity,
                                  onPressed: () {
                                    final cubit = context.read<HairTestCubit>();
                                    if (Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                    } else {
                                      context.go(RouteNames.mainShell);
                                    }
                                    Future.microtask(cubit.dismissReport);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_showStickyTabs && hasAi)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 880),
                            child: AiAssessmentCards(
                              aiAssessment: displayAiAssessment!,
                              language: _currentLanguage,
                              horizontalPadding: horizontalPadding,
                              selectedTab: _selectedAiTab,
                              onTabChanged: (tab) =>
                                  setState(() => _selectedAiTab = tab),
                              showTabsOnly: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 0.5),
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 8,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Primary action (full-width) ──────────────────────────
                  if (isCritical) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10.0),
                      child: AppButton(
                        height: 45,
                        width: double.infinity,
                        text: AssessmentTranslations.t(
                          'book_clinic_consultation',
                          _currentLanguage,
                        ),
                        variant: AppButtonVariant.filled,
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        icon: const Icon(
                          LucideIcons.calendarCheck,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: () =>
                            context.push(RouteNames.clinicAppointment),
                      ),
                    ),
                  ] else if (!aiUnavailable) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10.0),
                      child: AppButton(
                        height: 48,
                        width: double.infinity,
                        text: _isAddingRoutine
                            ? AssessmentTranslations.t(
                                'adding_care_plan',
                                _currentLanguage,
                              )
                            : AssessmentTranslations.t(
                                'open_daily_care_routine',
                                _currentLanguage,
                              ),
                        variant: AppButtonVariant.filled,
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        icon: const Icon(
                          LucideIcons.listChecks,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: _isAddingRoutine
                            ? null
                            : () => _saveAssessmentRoutine(
                                context,
                                careRoutineSteps,
                              ),
                      ),
                    ),
                  ],
                  // const SizedBox(height: 8),
                  // ── WhatsApp Doctor + Retest row (always visible) ────────
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          height: 44,
                          textStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          text: AssessmentTranslations.t(
                            'whatsapp_doctor_bottom',
                            _currentLanguage,
                          ),
                          variant: AppButtonVariant.outlined,
                          borderColor: AppColors.whatsapp,
                          foregroundColor: const Color(0xFF075E54),
                          icon: Image.asset(
                            'assets/icons/whatsapp.png',
                            width: 15,
                            height: 15,
                          ),
                          onPressed: () => _contactDoctorOnWhatsApp(state),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          height: 44,
                          text: state.isRetesting
                              ? AssessmentTranslations.text(
                                  'Continue assessment',
                                  _currentLanguage,
                                )
                              : AssessmentTranslations.t(
                                  'retake_hair_test',
                                  _currentLanguage,
                                ),
                          textStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          variant: AppButtonVariant.outlined,
                          icon: const Icon(
                            LucideIcons.refreshCw,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          onPressed: () {
                            context.read<HairTestCubit>().startRetest();
                            var currentLocation = '';
                            try {
                              currentLocation = GoRouterState.of(context)
                                  .matchedLocation;
                            } catch (_) {}
                            if (currentLocation != RouteNames.hairTest) {
                              context.push(RouteNames.hairTest);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
