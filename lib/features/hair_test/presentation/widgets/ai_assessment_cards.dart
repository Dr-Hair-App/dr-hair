import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_urls.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/models/ai_assessment_model.dart';
import '../localization/assessment_translations.dart';

/// AI screening summary, possible factors, nutrition, lifestyle, and daily routine.
class AiAssessmentCards extends StatefulWidget {
  final AiAssessmentModel aiAssessment;
  final VoidCallback? onRefresh;
  final bool isRefreshing;
  final Future<void> Function()? onGenerateDietPlan;
  final bool isGeneratingDietPlan;
  final String? dietPlanError;
  final Future<void> Function()? onGenerateRoutine;
  final bool isGeneratingRoutine;
  final String? routineError;
  final String? assessmentReferenceNo;
  final AssessmentLanguage language;
  final double? horizontalPadding;
  final int? selectedTab;
  final ValueChanged<int>? onTabChanged;
  final Key? tabsKey;
  final bool showHeaderOnly;
  final bool showTabsOnly;
  final bool showContentOnly;

  const AiAssessmentCards({
    super.key,
    required this.aiAssessment,
    this.onRefresh,
    this.isRefreshing = false,
    this.onGenerateDietPlan,
    this.isGeneratingDietPlan = false,
    this.dietPlanError,
    this.onGenerateRoutine,
    this.isGeneratingRoutine = false,
    this.routineError,
    this.assessmentReferenceNo,
    this.language = AssessmentLanguage.english,
    this.horizontalPadding,
    this.selectedTab,
    this.onTabChanged,
    this.tabsKey,
    this.showHeaderOnly = false,
    this.showTabsOnly = false,
    this.showContentOnly = false,
  });

  @override
  State<AiAssessmentCards> createState() => _AiAssessmentCardsState();
}

class _AiAssessmentCardsState extends State<AiAssessmentCards> {
  int _internalSelectedTab =
      0; // 0: Possible factors, 1: Diet Plan, 2: Lifestyle, 3: Daily Regimen

  int get _selectedTab => widget.selectedTab ?? _internalSelectedTab;

  void _onTabSelected(int id) {
    if (widget.onTabChanged != null) {
      widget.onTabChanged!(id);
    } else {
      setState(() => _internalSelectedTab = id);
    }
  }

  @override
  void didUpdateWidget(covariant AiAssessmentCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aiAssessment.nextStepType == 'doctor_appointment') {
      _internalSelectedTab = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ai = widget.aiAssessment;
    if (!ai.isAvailable) return _buildUnavailableCard();

    final hPadding = widget.horizontalPadding ?? 0.0;

    if (widget.showHeaderOnly) {
      if (hPadding > 0) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPadding),
          child: _buildScoreAndSummaryCard(ai),
        );
      }
      return _buildScoreAndSummaryCard(ai);
    }
    if (widget.showTabsOnly) {
      return KeyedSubtree(key: widget.tabsKey, child: _buildNavigationTabs(ai));
    }
    if (widget.showContentOnly) {
      final content = AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedTab),
          child: _buildActiveTabContent(ai),
        ),
      );
      if (hPadding > 0) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPadding),
          child: content,
        );
      }
      return content;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. AI Health Score & Clinical Summary Card
        if (hPadding > 0)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPadding),
            child: _buildScoreAndSummaryCard(ai),
          )
        else
          _buildScoreAndSummaryCard(ai),

        const SizedBox(height: 16),

        // 2. Interactive Navigation Tabs
        KeyedSubtree(key: widget.tabsKey, child: _buildNavigationTabs(ai)),

        const SizedBox(height: 16),

        // 3. Tab Content
        if (hPadding > 0)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPadding),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey<int>(_selectedTab),
                child: _buildActiveTabContent(ai),
              ),
            ),
          )
        else
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(
              key: ValueKey<int>(_selectedTab),
              child: _buildActiveTabContent(ai),
            ),
          ),
      ],
    );
  }

  Widget _buildUnavailableCard() {
    final status = widget.aiAssessment.aiStatus.toLowerCase().trim();
    final (title, message) = switch (status) {
      'queued' => (
        'AI assessment queued',
        'Your assessment is in the queue for AI analysis. You can check back shortly or try refreshing.',
      ),
      'processing' => (
        'AI assessment in progress',
        'AI is currently analyzing your assessment answers. You can check back shortly or try refreshing.',
      ),
      'failed' => (
        'AI assessment needs retry',
        'We couldn’t prepare a reliable result, so no AI score, stage, or product recommendation is shown. You can retry or ask a clinician to review your answers.',
      ),
      _ => (
        'AI assessment unavailable',
        'We couldn’t prepare a reliable result, so no AI score, stage, or product recommendation is shown. You can retry or ask a clinician to review your answers.',
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.info, size: 18, color: Color(0xFF64748B)),
              const SizedBox(width: 8),
              Text(
                AssessmentTranslations.text(title, widget.language),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            AssessmentTranslations.text(message, widget.language),
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: Color(0xFF475569),
            ),
          ),
          if (widget.onRefresh != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.isRefreshing ? null : widget.onRefresh,
                icon: widget.isRefreshing
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw, size: 15),
                label: Text(
                  AssessmentTranslations.text(
                    widget.isRefreshing ? 'Retrying…' : 'Try again',
                    widget.language,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScoreAndSummaryCard(AiAssessmentModel ai) {
    final score = ai.scalpHealthScore?.clamp(0, 100);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Badge
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF0284C7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.sparkles, color: Colors.white, size: 12),
                    SizedBox(width: 5),
                    Text(
                      'Dr. Hair Assistant',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  AssessmentTranslations.t('screening_result', widget.language),
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                score?.toString() ?? '—',
                style: const TextStyle(
                  fontSize: 34,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  letterSpacing: -1.2,
                ),
              ),
              if (score != null)
                const Padding(
                  padding: EdgeInsets.only(left: 3, bottom: 4),
                  child: Text(
                    '/100',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AssessmentTranslations.translateStage(
                    ai.stageClassification,
                    widget.language,
                  ),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),

          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    AssessmentTranslations.t(
                      'ai_guidance_disclaimer',
                      widget.language,
                    ),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (ai.summary.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEDF2F7)),
              ),
              child: Text(
                ai.summary,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: Color(0xFF334155),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNavigationTabs(AiAssessmentModel ai) {
    final tabs = <({int id, String title, IconData icon})>[
      (
        id: 0,
        title: AssessmentTranslations.t(
          'tab_possible_factors',
          widget.language,
        ),
        icon: LucideIcons.activity,
      ),
      (
        id: 1,
        title: AssessmentTranslations.t('tab_diet_plan', widget.language),
        icon: LucideIcons.utensils,
      ),
      (
        id: 2,
        title: AssessmentTranslations.t('tab_lifestyle', widget.language),
        icon: LucideIcons.shieldCheck,
      ),
      (
        id: 3,
        title: AssessmentTranslations.t('tab_regimen', widget.language),
        icon: LucideIcons.clock,
      ),
    ];

    final double hPadding = widget.horizontalPadding ?? 16.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: hPadding),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final isSelected = _selectedTab == tab.id;
          final isLast = index == tabs.length - 1;
          return Padding(
            padding: EdgeInsets.only(right: isLast ? 0 : 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _onTabSelected(tab.id),
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tab.icon,
                        size: 14,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tab.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildActiveTabContent(AiAssessmentModel ai) {
    switch (_selectedTab) {
      case 0:
        return _buildRootCausesTab(ai.rootCauses);
      case 1:
        return _buildDietPlanTab(ai);
      case 2:
        return _buildLifestyleTab(ai.lifestyleGuidance);
      case 3:
      default:
        return _buildRegimenTab(ai);
    }
  }

  Widget _buildRootCausesTab(List<AiRootCause> rootCauses) {
    if (rootCauses.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            AssessmentTranslations.text(
              'No possible contributors were identified from these answers.',
              widget.language,
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('root_causes_tab'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(
            AssessmentTranslations.text(
              'Possible contributors based on your answers. These are not confirmed causes; ask a clinician if you are unsure.',
              widget.language,
            ),
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        ...rootCauses.map(
          (cause) => Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x060F172A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AssessmentTranslations.translateRootCauseFactor(
                    cause.factor,
                    widget.language,
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AssessmentTranslations.translateRootCauseExplanation(
                    cause.factor,
                    cause.explanation,
                    widget.language,
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDietPlanTab(AiAssessmentModel ai) {
    final customPlan = ai.customMealPlan;
    final days = customPlan?['days'] is List
        ? (customPlan!['days'] as List).whereType<Map>().toList()
        : const <Map>[];
    return Container(
      key: const ValueKey('diet_plan_tab'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (customPlan != null && days.isNotEmpty) ...[
            _buildGeneratedMealPlan(context, customPlan, days),
            const SizedBox(height: 12),
          ] else ...[
            Text(
              AssessmentTranslations.text(
                'Create a meal plan from your assessment answers. Add your food preference and allergy details first so the plan can respect them.',
                widget.language,
              ),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.dietPlanError != null) ...[
            Text(
              widget.dietPlanError!,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.onGenerateDietPlan != null)
            AppButton(
              height: 44,
              isLoading: widget.isGeneratingDietPlan,
              icon: const Icon(LucideIcons.sparkles, size: 16),
              text: AssessmentTranslations.text(
                widget.isGeneratingDietPlan
                    ? 'Creating your meal plan…'
                    : customPlan == null
                    ? 'Create a 7-day meal plan with AI'
                    : 'Create a new 7-day meal plan',
                widget.language,
              ),
              variant: AppButtonVariant.outlined,
              borderRadius: BorderRadius.circular(12),
              onPressed: widget.isGeneratingDietPlan
                  ? null
                  : widget.onGenerateDietPlan,
            ),
        ],
      ),
    );
  }

  Widget _buildGeneratedMealPlan(
    BuildContext context,
    Map<String, dynamic> plan,
    List<Map> days,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF99F6E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AssessmentTranslations.text(
              'Your 7-day meal plan',
              widget.language,
            ),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF115E59),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AssessmentTranslations.text(
              'General nutrition guidance · not a diagnosis or treatment plan',
              widget.language,
            ),
            style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
          ),
          if ((plan['summary']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              plan['summary'].toString(),
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF334155),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (final day in days)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day['day']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                  for (final meal
                      in (day['meals'] is List
                          ? day['meals'] as List
                          : const []))
                    if (meal is Map)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${meal['type'] ?? 'Meal'} · ${meal['name'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          if ((plan['safety_note']?.toString() ?? '').isNotEmpty)
            Text(
              plan['safety_note'].toString(),
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: Color(0xFF64748B),
              ),
            ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () {
              final ref = widget.assessmentReferenceNo?.trim() ?? '';
              final universalLink = ref.isNotEmpty
                  ? AppUrls.assessmentUniversalLink(ref)
                  : AppUrls.websiteUrl;
              final appLink = ref.isNotEmpty
                  ? '\n• App Deep Link: ${AppUrls.assessmentAppDeepLink(ref)}'
                  : '';
              WhatsAppLauncher.launch(
                message:
                    'Hello Dr. Hair Clinician,\n\nI would like a review of my AI nutrition & meal plan as it may need clinical adjustment.\n• Assessment Ref: ${ref.isNotEmpty ? ref : "N/A"}\n• Assessment Link: $universalLink$appLink\n\nPlease advise. Thank you!',
              );
            },
            icon: const Icon(LucideIcons.flag, size: 15),
            label: Text(
              AssessmentTranslations.text(
                'Report a plan that seems unsuitable',
                widget.language,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLifestyleTab(AiLifestyleGuidance lifestyle) {
    return Container(
      key: const ValueKey('lifestyle_tab'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lifestyle.summary.isNotEmpty) ...[
            Text(
              lifestyle.summary,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Scalp Care Tips
          if (lifestyle.scalpCareTips.isNotEmpty) ...[
            Row(
              children: [
                Icon(LucideIcons.sparkles, color: AppColors.primary, size: 16),
                SizedBox(width: 6),
                Text(
                  AssessmentTranslations.text(
                    'Scalp Hygiene & Washing',
                    widget.language,
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...lifestyle.scalpCareTips.map(
              (tip) => _buildBulletItem(
                text: tip,
                iconColor: AppColors.primary,
                bgColor: const Color(0xFFF0FDFA),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Oiling Rules
          if (lifestyle.oilingRules.isNotEmpty) ...[
            Row(
              children: [
                Icon(LucideIcons.droplets, color: Color(0xFFD97706), size: 16),
                SizedBox(width: 6),
                Text(
                  AssessmentTranslations.text(
                    'Trichology Oiling Guidelines',
                    widget.language,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...lifestyle.oilingRules.map(
              (rule) => _buildBulletItem(
                text: rule,
                iconColor: const Color(0xFFD97706),
                bgColor: const Color(0xFFFFFBEB),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Sleep & Stress
          if (lifestyle.sleepAndStress.isNotEmpty) ...[
            Row(
              children: [
                Icon(LucideIcons.moon, color: Color(0xFF6366F1), size: 16),
                SizedBox(width: 6),
                Text(
                  AssessmentTranslations.text(
                    'Restorative Sleep & Cortisol Management',
                    widget.language,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4338CA),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...lifestyle.sleepAndStress.map(
              (item) => _buildBulletItem(
                text: item,
                iconColor: const Color(0xFF6366F1),
                bgColor: const Color(0xFFEEF2FF),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRegimenTab(AiAssessmentModel ai) {
    final customRoutine = ai.customRoutine;
    final List<dynamic> customSteps = customRoutine?['steps'] is List
        ? (customRoutine!['steps'] as List)
        : const [];

    return Column(
      key: const ValueKey('regimen_tab'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Daily Steps Timeline
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060F172A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.calendarCheck2,
                        color: AppColors.primary,
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        AssessmentTranslations.text(
                          'AI care routine',
                          widget.language,
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  if (widget.onGenerateRoutine != null)
                    TextButton.icon(
                      onPressed: widget.isGeneratingRoutine
                          ? null
                          : widget.onGenerateRoutine,
                      icon: widget.isGeneratingRoutine
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : const Icon(
                              LucideIcons.sparkles,
                              size: 14,
                              color: AppColors.primary,
                            ),
                      label: Text(
                        widget.isGeneratingRoutine
                            ? AssessmentTranslations.text(
                                'Generating...',
                                widget.language,
                              )
                            : AssessmentTranslations.text(
                                'AI Daily Routine',
                                widget.language,
                              ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              if (widget.routineError != null) ...[
                //  const SizedBox(height: 8),
                Text(
                  widget.routineError!,
                  style: const TextStyle(fontSize: 11.5, color: Colors.red),
                ),
              ],
              // const SizedBox(height: 8),
              if (customSteps.isNotEmpty) ...[
                ...customSteps.map((step) {
                  final title = AssessmentTranslations.text(
                    step['title']?.toString() ?? 'Care Step',
                    widget.language,
                  );
                  final subtitle = step['subtitle']?.toString() ?? '';
                  final timeOfDay = AssessmentTranslations.text(
                    step['time_of_day']?.toString() ?? 'Daily',
                    widget.language,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            timeOfDay,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              if (subtitle.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ] else ...[
                Text(
                  AssessmentTranslations.text(
                    'Generate a routine from this assessment when you are ready. It will not be added to your daily tracker automatically.',
                    widget.language,
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBulletItem({
    required String text,
    required Color iconColor,
    required Color bgColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(LucideIcons.check, size: 10, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
