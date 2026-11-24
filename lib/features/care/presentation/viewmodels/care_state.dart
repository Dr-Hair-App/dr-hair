import '../../data/services/care_notification_service.dart';
import '../../domain/models/care_models.dart';

class CareState {
  final List<ProgressCheckIn> checkIns;
  final List<RoutineTask> routineTasks;
  final List<CareReminder> reminders;
  final List<List<DietMeal>> dietPlans;
  final List<DietMeal> assistantDietMeals;
  final List<DietFoodSuggestion> patientDietSuggestions;
  final String assistantDietTitle;
  final int currentDietDay;
  final String dietTreatmentName;
  final String dietDoctorName;
  final bool isLoadingDiet;
  final bool isSavingDietSuggestions;
  final String? dietPlanError;
  final int waterCups;
  final List<String> routineCompletionDays;
  final List<CareOrder> orders;
  final NotificationPermissionStatus notificationPermissionStatus;
  final bool isLoadingReminders;
  final List<CareEvent> careEvents;
  final bool isCareEventSyncPending;

  const CareState({
    this.checkIns = const [],
    this.routineTasks = const [],
    this.reminders = const [],
    this.dietPlans = const [],
    this.assistantDietMeals = const [],
    this.patientDietSuggestions = const [],
    this.assistantDietTitle = '',
    this.currentDietDay = 0,
    this.dietTreatmentName = '',
    this.dietDoctorName = '',
    this.isLoadingDiet = false,
    this.isSavingDietSuggestions = false,
    this.dietPlanError,
    this.waterCups = 0,
    this.routineCompletionDays = const [],
    this.orders = const [],
    this.notificationPermissionStatus =
        NotificationPermissionStatus.notDetermined,
    this.isLoadingReminders = false,
    this.careEvents = const [],
    this.isCareEventSyncPending = false,
  });

  int get completedRoutineCount =>
      routineTasks.where((t) => t.isCompleted).length;

  double get routineProgress =>
      routineTasks.isEmpty ? 0 : completedRoutineCount / routineTasks.length;

  int get routineStreakDays {
    final days = routineCompletionDays.toSet();
    var streak = 0;
    final today = DateTime.now();
    for (var offset = 0; offset < 365; offset++) {
      final date = today.subtract(Duration(days: offset));
      final key =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      if (!days.contains(key)) break;
      streak++;
    }
    return streak;
  }

  CareState copyWith({
    List<ProgressCheckIn>? checkIns,
    List<RoutineTask>? routineTasks,
    List<CareReminder>? reminders,
    List<List<DietMeal>>? dietPlans,
    List<DietMeal>? assistantDietMeals,
    List<DietFoodSuggestion>? patientDietSuggestions,
    String? assistantDietTitle,
    int? currentDietDay,
    String? dietTreatmentName,
    String? dietDoctorName,
    bool? isLoadingDiet,
    bool? isSavingDietSuggestions,
    String? dietPlanError,
    bool clearDietPlanError = false,
    int? waterCups,
    List<String>? routineCompletionDays,
    List<CareOrder>? orders,
    NotificationPermissionStatus? notificationPermissionStatus,
    bool? isLoadingReminders,
    List<CareEvent>? careEvents,
    bool? isCareEventSyncPending,
  }) {
    return CareState(
      checkIns: checkIns ?? this.checkIns,
      routineTasks: routineTasks ?? this.routineTasks,
      reminders: reminders ?? this.reminders,
      dietPlans: dietPlans ?? this.dietPlans,
      assistantDietMeals: assistantDietMeals ?? this.assistantDietMeals,
      patientDietSuggestions:
          patientDietSuggestions ?? this.patientDietSuggestions,
      assistantDietTitle: assistantDietTitle ?? this.assistantDietTitle,
      currentDietDay: currentDietDay ?? this.currentDietDay,
      dietTreatmentName: dietTreatmentName ?? this.dietTreatmentName,
      dietDoctorName: dietDoctorName ?? this.dietDoctorName,
      isLoadingDiet: isLoadingDiet ?? this.isLoadingDiet,
      isSavingDietSuggestions:
          isSavingDietSuggestions ?? this.isSavingDietSuggestions,
      dietPlanError: clearDietPlanError
          ? null
          : dietPlanError ?? this.dietPlanError,
      waterCups: waterCups ?? this.waterCups,
      routineCompletionDays:
          routineCompletionDays ?? this.routineCompletionDays,
      orders: orders ?? this.orders,
      notificationPermissionStatus:
          notificationPermissionStatus ?? this.notificationPermissionStatus,
      isLoadingReminders: isLoadingReminders ?? this.isLoadingReminders,
      careEvents: careEvents ?? this.careEvents,
      isCareEventSyncPending:
          isCareEventSyncPending ?? this.isCareEventSyncPending,
    );
  }
}
