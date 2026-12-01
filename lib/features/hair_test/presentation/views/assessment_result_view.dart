import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/widgets/app_button.dart';
import '../viewmodels/hair_test_cubit.dart';
import '../viewmodels/hair_test_state.dart';
import '../localization/assessment_form_strings.dart';
import 'assessment_report_view.dart';

/// Standalone screen dedicated to viewing the Clinical Hair Assessment Result.
/// Accessible from Profile ("Assessment result") and direct navigation.
class AssessmentResultView extends StatelessWidget {
  final HairTestCubit? cubit;
  final String? referenceNo;

  const AssessmentResultView({super.key, this.cubit, this.referenceNo});

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider.value(
        value: cubit!,
        child: _AssessmentResultContent(referenceNo: referenceNo),
      );
    }
    final existingCubit = context.read<HairTestCubit?>();
    if (existingCubit != null) {
      return _AssessmentResultContent(referenceNo: referenceNo);
    }
    return BlocProvider(
      create: (_) => HairTestCubit()..loadSavedState(),
      child: _AssessmentResultContent(referenceNo: referenceNo),
    );
  }
}

class _AssessmentResultContent extends StatefulWidget {
  final String? referenceNo;

  const _AssessmentResultContent({this.referenceNo});

  @override
  State<_AssessmentResultContent> createState() =>
      _AssessmentResultContentState();
}

class _AssessmentResultContentState extends State<_AssessmentResultContent> {
  bool _loadingReference = false;

  @override
  void initState() {
    super.initState();
    _loadingReference = widget.referenceNo?.trim().isNotEmpty == true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final hairCubit = context.read<HairTestCubit?>();
        if (widget.referenceNo != null &&
            widget.referenceNo!.trim().isNotEmpty) {
          _loadReference();
        }
        hairCubit?.refreshClinicalReports();
      }
    });
  }

  Future<void> _loadReference() async {
    final reference = widget.referenceNo?.trim() ?? '';
    if (reference.isEmpty) return;
    if (mounted) setState(() => _loadingReference = true);
    await context.read<HairTestCubit>().loadAssessmentByReference(reference);
    if (mounted) setState(() => _loadingReference = false);
  }

  @override
  void didUpdateWidget(covariant _AssessmentResultContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.referenceNo != widget.referenceNo &&
        widget.referenceNo?.trim().isNotEmpty == true) {
      _loadingReference = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadReference();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HairTestCubit, HairTestState>(
      builder: (context, state) {
        final hasRef =
            widget.referenceNo != null && widget.referenceNo!.trim().isNotEmpty;
        if (hasRef &&
            (state.referenceNo != widget.referenceNo!.trim() ||
                (state.isRetesting && !state.isSubmitted))) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                AssessmentFormStrings.text(
                  'Assessment Result',
                  'en',
                ),
              ),
            ),
            body: Center(
              child: _loadingReference
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AssessmentFormStrings.text(
                            'This assessment could not be loaded.',
                            'en',
                          ),
                        ),
                        TextButton(
                          onPressed: _loadReference,
                          child: Text(
                            AssessmentFormStrings.text(
                              'Try again',
                              'en',
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          );
        }
        final bool hasReport =
            state.isCompleted ||
            state.isSubmitted ||
            state.clinicalReports.isNotEmpty;

        if (hasReport) {
          return AssessmentReportView(state: state);
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(
                LucideIcons.arrowLeft,
                color: AppColors.primaryDark,
              ),
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  context.go(RouteNames.profile);
                }
              },
            ),
            centerTitle: true,
            title: Text(
              AssessmentFormStrings.text(
                'Assessment Result',
                'en',
              ),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: AppColors.primary5,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.clipboardCheck,
                          color: AppColors.primary,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        AssessmentFormStrings.text(
                          'No Assessment Result Yet',
                          'en',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AssessmentFormStrings.text(
                          'Complete your hair assessment to review your answers and explore care options.',
                          'en',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryDark,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        text: AssessmentFormStrings.text(
                          'Take Hair Assessment',
                          'en',
                        ),
                        variant: AppButtonVariant.filled,
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        onPressed: () => context.push(RouteNames.hairTest),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
