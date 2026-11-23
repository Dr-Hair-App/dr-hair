import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/features/care/data/services/care_notification_service.dart';
import 'package:dr_hair/features/care/domain/models/care_models.dart';

void main() {
  const pendingTask = RoutineTask(
    id: 'routine-1',
    title: 'Gentle scalp wash',
    subtitle: 'Wash as advised',
    category: 'Cleansing',
    timeOfDay: 'Morning',
  );

  group('Routine evening follow-up schedule', () {
    test('schedules the next 9 PM check-ins while a routine is pending', () {
      final times = CareNotificationService.routineIncompleteFollowUpTimes(
        tasks: const [pendingTask],
        now: DateTime(2026, 11, 21, 8),
        lookAheadDays: 3,
      );

      expect(times, [
        DateTime(2026, 11, 21, 21),
        DateTime(2026, 11, 22, 21),
        DateTime(2026, 11, 23, 21),
      ]);
    });

    test('suppresses today’s 9 PM follow-up after all steps are complete', () {
      final times = CareNotificationService.routineIncompleteFollowUpTimes(
        tasks: [pendingTask.copyWith(isCompleted: true)],
        now: DateTime(2026, 11, 21, 20),
        lookAheadDays: 3,
      );

      expect(times, [
        DateTime(2026, 11, 22, 21),
        DateTime(2026, 11, 23, 21),
      ]);
    });

    test('does not send an overdue notification or schedule without routine tasks', () {
      final lateTimes = CareNotificationService.routineIncompleteFollowUpTimes(
        tasks: const [pendingTask],
        now: DateTime(2026, 11, 21, 22),
        lookAheadDays: 2,
      );
      final noRoutineTimes = CareNotificationService.routineIncompleteFollowUpTimes(
        tasks: const [],
        now: DateTime(2026, 11, 21, 8),
        lookAheadDays: 2,
      );

      expect(lateTimes, [DateTime(2026, 11, 22, 21)]);
      expect(noRoutineTimes, isEmpty);
    });
  });
}
