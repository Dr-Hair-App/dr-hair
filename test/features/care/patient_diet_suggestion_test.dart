import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/features/care/domain/models/care_models.dart';

void main() {
  group('patient food schedule cadence', () {
    final start = DateTime(2026, 11, 23); // Monday

    test('daily entries are due on and after their start date', () {
      final item = DietFoodSuggestion(
        id: 'food_daily',
        name: 'Oats',
        frequency: 'daily',
        startDate: '2026-11-23',
      );
      expect(item.isDueOn(start), isTrue);
      expect(item.isDueOn(DateTime(2026, 11, 24)), isTrue);
      expect(item.isDueOn(DateTime(2026, 11, 22)), isFalse);
    });

    test('alternate day schedule anchors on the selected start date', () {
      final item = DietFoodSuggestion(
        id: 'food_alt',
        name: 'Lentils',
        frequency: 'alternate_days',
        startDate: '2026-11-23',
      );
      expect(item.isDueOn(start), isTrue);
      expect(item.isDueOn(DateTime(2026, 11, 24)), isFalse);
      expect(item.isDueOn(DateTime(2026, 11, 25)), isTrue);
    });

    test('weekly schedule follows ISO weekdays', () {
      final item = DietFoodSuggestion(
        id: 'food_weekly',
        name: 'Spinach',
        frequency: 'weekly',
        weekdays: const [1, 5],
        startDate: '2026-11-23',
      );
      expect(item.isDueOn(start), isTrue);
      expect(item.isDueOn(DateTime(2026, 11, 24)), isFalse);
      expect(item.isDueOn(DateTime(2026, 11, 27)), isTrue);
    });
  });
}
