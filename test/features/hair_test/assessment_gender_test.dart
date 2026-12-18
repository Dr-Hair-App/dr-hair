import 'dart:io';

import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/assessment_gender_config.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gender choices match the web and image assets exist', () {
    expect(assessmentGender(' female '), 'Female');
    expect(assessmentGender(null), isNull);
    expect(
      assessmentPatterns('Male').where((p) => p.$1.startsWith('Stage')),
      hasLength(7),
    );
    expect(
      assessmentPatterns('Female').where((p) => p.$1.startsWith('Stage')),
      hasLength(7),
    );
    for (final gender in ['Male', 'Female']) {
      for (final pattern in assessmentPatterns(gender)) {
        expect(File(pattern.$2).existsSync(), isTrue, reason: pattern.$2);
      }
    }
    expect(assessmentEvents('Female'), contains('Pregnancy or childbirth'));
    expect(
      assessmentEvents('Male'),
      isNot(contains('Pregnancy or childbirth')),
    );
    expect(assessmentAreas('Other'), contains('Center part'));
  });

  test(
    'switching gender clears dependent answers and preserves shared answers',
    () async {
      final cache = AppLocalCache.inMemory();
      final cubit = HairTestCubit(cache: cache);
      cubit
        ..selectGender('Female')
        ..selectPrimaryConcern('Stage 2')
        ..selectDuration('Less than 6 months')
        ..selectMainConcern('Widening center part')
        ..selectRecentEvents('Pregnancy or childbirth');
      cubit.selectGender('Male');
      expect(cubit.state.primaryConcern, isNull);
      expect(cubit.state.mainConcern, isNull);
      expect(cubit.state.recentEvents, isNull);
      expect(cubit.state.duration, 'Less than 6 months');
      await cubit.nextStep();
      expect(cubit.state.currentStep, 0);
      cubit
        ..selectPrimaryConcern('Stage 7')
        ..selectMainConcern('Crown thinning')
        ..selectRecentEvents('Prefer not to say');
      await cubit.nextStep();
      expect(cubit.state.currentStep, 1);
      await cubit.close();
      final restored = HairTestCubit(cache: cache);
      await restored.loadSavedState();
      expect(restored.state.selectedGender, 'Male');
      expect(restored.state.primaryConcern, 'Stage 7');
      expect(restored.state.mainConcern, 'Crown thinning');
      expect(restored.state.recentEvents, 'Prefer not to say');
      await restored.close();
    },
  );
}
