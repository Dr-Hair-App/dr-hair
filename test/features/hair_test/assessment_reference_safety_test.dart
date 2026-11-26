import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/hair_test/presentation/views/assessment_result_view.dart';
import 'package:dr_hair/features/treatment/data/patient_clinical_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _ClinicalApi extends PatientClinicalApi {
  Map<String, dynamic> record = {
    'assessments': [],
    'reports': [],
    'care_plans': [],
  };
  @override
  Future<Map<String, dynamic>> getClinicalRecord(String token) async => record;
}

void main() {
  test(
    'loading an older assessment never reuses answers from another report',
    () async {
      final api = _ClinicalApi();
      final cubit = HairTestCubit(
        cache: AppLocalCache.inMemory(),
        clinicalApi: api,
      );
      await cubit.bindPatient('synthetic', sessionToken: 'synthetic-token');
      cubit.emit(
        cubit.state.copyWith(
          isCompleted: true,
          isSubmitted: true,
          referenceNo: 'NEW',
          primaryConcern: 'New report concern',
          dandruff: 'New report scalp',
          photos: {'Front Hairline': 'https://example.test/new.jpg'},
          doctorCarePlan: {'instructions': 'New report plan'},
        ),
      );
      api.record = {
        'assessments': [
          {
            'reference_no': 'OLD',
            'full_name': 'Synthetic',
            'main_concern': 'Old report concern',
            'status': 'submitted',
          },
        ],
        'reports': [],
        'care_plans': [],
      };
      expect(await cubit.loadAssessmentByReference('OLD'), isTrue);
      expect(cubit.state.referenceNo, 'OLD');
      expect(cubit.state.primaryConcern, 'Old report concern');
      expect(cubit.state.dandruff, isNull);
      expect(cubit.state.photos, isEmpty);
      expect(cubit.state.doctorCarePlan, isNull);
      await cubit.close();
    },
  );

  testWidgets(
    'an unavailable link never shows the previous assessment under a new reference',
    (tester) async {
      final cubit = HairTestCubit(cache: AppLocalCache.inMemory());
      cubit.emit(
        cubit.state.copyWith(
          isCompleted: true,
          isSubmitted: true,
          referenceNo: 'OLD',
          name: 'Previous patient data',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: AssessmentResultView(cubit: cubit, referenceNo: 'MISSING'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('This assessment could not be loaded.'), findsOneWidget);
      expect(find.textContaining('Previous patient data'), findsNothing);
      expect(cubit.state.referenceNo, 'OLD');
      await tester.pumpWidget(const SizedBox.shrink());
      await cubit.close();
    },
  );

  testWidgets('an unfinished retest is not displayed as the previous report', (
    tester,
  ) async {
    final cubit = HairTestCubit(cache: AppLocalCache.inMemory());
    cubit.emit(
      cubit.state.copyWith(
        isCompleted: true,
        isSubmitted: false,
        isRetesting: true,
        referenceNo: 'OLD',
        primaryConcern: 'Unfinished retest answer',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AssessmentResultView(cubit: cubit, referenceNo: 'OLD'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('This assessment could not be loaded.'), findsOneWidget);
    expect(find.textContaining('Unfinished retest answer'), findsNothing);
    expect(cubit.state.isRetesting, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}
