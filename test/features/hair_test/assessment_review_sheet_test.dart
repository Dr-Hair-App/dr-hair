import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_state.dart';
import 'package:dr_hair/features/hair_test/presentation/widgets/assessment_review_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'review displays answers, photo status, edit and submit actions',
    (tester) async {
      int? edited;
      var submitted = false;
      const state = HairTestState(
        primaryConcern: 'Hair shedding',
        duration: 'Less than 6 months',
        photos: {'Front Hairline': '/missing/photo.jpg'},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssessmentReviewSheet(
              state: state,
              onEdit: (step) => edited = step,
              onSubmit: () => submitted = true,
            ),
          ),
        ),
      );
      expect(find.text('Hair shedding'), findsOneWidget);
      expect(find.text('Not provided'), findsWidgets);
      await tester.tap(find.text('Edit').first);
      expect(edited, 0);
      await tester.tap(find.text('Submit assessment'));
      expect(submitted, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
