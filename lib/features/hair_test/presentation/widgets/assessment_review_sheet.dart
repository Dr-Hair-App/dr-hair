import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../care/presentation/widgets/care_widgets.dart';
import '../../domain/models/hair_photo_analysis.dart';
import '../viewmodels/hair_test_state.dart';
import '../localization/assessment_form_strings.dart';

/// A read-only checkpoint; editing returns to the actual questionnaire step.
class AssessmentReviewSheet extends StatelessWidget {
  const AssessmentReviewSheet({
    super.key,
    required this.state,
    required this.onEdit,
    required this.onSubmit,
  });
  final HairTestState state;
  final ValueChanged<int> onEdit;
  final VoidCallback onSubmit;

  String _status(HairPhotoAnalysis? value) => switch (value?.status) {
    HairDetectionStatus.hairDetected => 'Checked',
    HairDetectionStatus.analyzing => 'Checking',
    HairDetectionStatus.notHair ||
    HairDetectionStatus.lowClarity ||
    HairDetectionStatus.personMismatch => 'Please review',
    _ => 'Check unavailable',
  };

  @override
  Widget build(BuildContext context) {
    final answers = <(String, String?, int)>[
      ('Hair concern', state.primaryConcern ?? state.stage, 0),
      ('Duration', state.duration, 1),
      ('Scalp', state.dandruff, 2),
      ('Stress', state.stressLevel, 3),
      ('Digestion', state.gutHealth, 4),
      ('Family history', state.familyHistory, 5),
      ('Change in hair loss', state.hairFallTrend, 6),
      ('Scalp symptoms', state.scalpSymptoms, 7),
      ('Allergies', state.allergyStatus, 8),
      ('Medicines and supplements', state.currentMedicationsStatus, 8),
      if (state.allergyDetails.trim().isNotEmpty)
        ('Allergy details', state.allergyDetails, 8),
      if (state.currentMedications.trim().isNotEmpty)
        ('Medicine details', state.currentMedications, 8),
      if (state.medicalConditions.trim().isNotEmpty)
        ('Medical conditions', state.medicalConditions, 8),
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .85,
        child: Column(
          children: [
            ListTile(
              title: Text(
                AssessmentFormStrings.text(
                  'Review your assessment',
                  'en',
                ),
              ),
              subtitle: Text(
                AssessmentFormStrings.text(
                  'Check your answers and photos before submitting.',
                  'en',
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (title, value, step) in answers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AssessmentFormStrings.text(title, 'en'),
                      ),
                      subtitle: Text(
                        AssessmentFormStrings.text(
                          value?.trim().isNotEmpty == true
                              ? value!
                              : 'Not provided',
                          'en',
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () => onEdit(step),
                        child: Text(
                          AssessmentFormStrings.text(
                            'Edit',
                            'en',
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AssessmentFormStrings.text(
                            'Scalp photos',
                            'en',
                          ),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => onEdit(9),
                        child: Text(
                          AssessmentFormStrings.text(
                            'Edit',
                            'en',
                          ),
                        ),
                      ),
                    ],
                  ),
                  for (final label in HairTestState.requiredPhotoLabels)
                    if (state.photos[label] case final path?)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 52,
                            child: buildCarePhotoWidget(
                              state.optimizedPhotos[label] ?? path,
                              height: 52,
                            ),
                          ),
                        ),
                        title: Text(
                          AssessmentFormStrings.text(label, 'en'),
                        ),
                        subtitle: Text(
                          AssessmentFormStrings.text(
                            _status(state.photoAnalysis[label]),
                            'en',
                          ),
                        ),
                        trailing: const Icon(
                          LucideIcons.image,
                          color: AppColors.primary,
                        ),
                      ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onSubmit,
                  child: Text(
                    AssessmentFormStrings.text(
                      'Submit assessment',
                      'en',
                    ),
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
