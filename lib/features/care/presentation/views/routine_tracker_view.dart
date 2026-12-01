import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_motion.dart';
import '../../../../core/routes/route_names.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_form_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../../data/services/care_notification_service.dart';
import '../viewmodels/care_cubit.dart';
import '../viewmodels/care_state.dart';
import '../widgets/add_reminder_bottom_sheet.dart';
import '../widgets/add_routine_task_bottom_sheet.dart';
import '../widgets/care_widgets.dart';

/// 1. Routine Tracker View
/// Allows users to view today's regimen progress, maintain daily streaks, and mark treatment steps done.
class RoutineTrackerView extends StatelessWidget {
  const RoutineTrackerView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CareCubit, CareState>(
      builder: (context, state) {
        final progress = state.routineProgress;
        final isAllCompleted = progress >= 1.0 && state.routineTasks.isNotEmpty;
        final routineReminderMatches = state.reminders.where(
          (reminder) =>
              reminder.id == CareNotificationService.routineReminderId,
        );
        final routineReminder = routineReminderMatches.isEmpty
            ? null
            : routineReminderMatches.first;
        final today = DateTime.now();
        final weekStart = today.subtract(Duration(days: today.weekday - 1));

        return CarePageScaffold(
          title: 'Daily Routine',
          actions: [
            IconButton(
              tooltip: 'Reset daily steps',
              icon: const Icon(
                LucideIcons.rotateCcw,
                color: AppColors.primary,
                size: 18,
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                context.read<CareCubit>().resetTodayRoutine();
              },
            ),
            IconButton(
              tooltip: 'Add new task',
              icon: const Icon(
                LucideIcons.plus,
                color: AppColors.primary,
                size: 20,
              ),
              onPressed: () => AddRoutineTaskBottomSheet.show(context),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Progress & Streak Card
              careCard(
                backgroundColor: isAllCompleted
                    ? const Color(0xFFECFDF5)
                    : Colors.white,
                border: Border.all(
                  color: isAllCompleted
                      ? const Color(0xFF10B981)
                      : AppColors.border,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAllCompleted
                                  ? 'Daily regimen complete'
                                  : 'Today’s Care Progress',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${state.completedRoutineCount} of ${state.routineTasks.length} steps complete',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFFEDD5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.flame,
                                size: 14,
                                color: Color(0xFFEA580C),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${state.routineStreakDays}-day streak',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFEA580C),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: progress),
                        duration: AppMotion.duration(
                          context,
                          AppMotion.entrance,
                        ),
                        builder: (context, value, child) =>
                            LinearProgressIndicator(
                              borderRadius: BorderRadius.circular(8),
                              value: value,
                              minHeight: 8,
                              backgroundColor: AppColors.primary5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isAllCompleted
                                    ? const Color(0xFF10B981)
                                    : AppColors.primary,
                              ),
                            ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Weekly check-in dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                          .asMap()
                          .entries
                          .map((entry) {
                            final idx = entry.key;
                            final label = entry.value;
                            final date = weekStart.add(Duration(days: idx));
                            final dayKey =
                                '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                            final isPassed = state.routineCompletionDays
                                .contains(dayKey);
                            final isToday = date.weekday == today.weekday;
                            return Column(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isToday
                                        ? AppColors.primary
                                        : (isPassed
                                              ? const Color(0xFF10B981)
                                              : AppColors.background),
                                    border: Border.all(
                                      color: isToday
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      isToday
                                          ? (isAllCompleted
                                                ? LucideIcons.check
                                                : LucideIcons.clock)
                                          : (isPassed
                                                ? LucideIcons.check
                                                : LucideIcons.circle),
                                      size: 14,
                                      color: isPassed || isToday
                                          ? Colors.white
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isToday
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isToday
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            );
                          })
                          .toList(),
                    ),
                  ],
                ),
              ),

              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: TextButton.icon(
                      onPressed: () async {
                        final careCubit = context.read<CareCubit>();
                        if (careCubit.state.notificationPermissionStatus !=
                            NotificationPermissionStatus.granted) {
                          await careCubit.requestNotificationPermission();
                        }
                        if (!context.mounted) return;
                        await AddReminderBottomSheet.show(
                          context,
                          reminderToEdit: routineReminder,
                          initialReminderId:
                              CareNotificationService.routineReminderId,
                          initialTitle: 'Daily routine reminder',
                          initialTreatmentType: 'Custom Care',
                          initialTime: const TimeOfDay(hour: 8, minute: 0),
                          initialRepeatDays: const [1, 2, 3, 4, 5, 6, 7],
                        );
                      },
                      icon: const Icon(LucideIcons.bell, size: 15),
                      label: Text(
                        routineReminder?.isEnabled == true
                            ? 'Daily · ${routineReminder!.time.format(context)}'
                            : 'Set daily reminder',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: TextButton.icon(
                      onPressed: () => context.push(RouteNames.progress),
                      icon: const Icon(LucideIcons.camera, size: 15),
                      label: const Text(
                        'View progress journal',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),

              careSectionHeader(
                title: 'TODAY’S CARE STEPS',
                subtitle: 'Mark each step complete or skip it for today',
              ),

              Align(
                alignment: Alignment.centerLeft,
                child: AppButton(
                  height: 38,
                  text: 'Report a symptom',
                  icon: const Icon(LucideIcons.heartPulse, size: 16),
                  variant: AppButtonVariant.outlined,
                  foregroundColor: AppColors.primary,
                  borderColor: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                  onPressed: () => _showSymptomCheckIn(context),
                ),
              ),

              if (state.routineTasks.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 36,
                    horizontal: 20,
                  ),
                  margin: const EdgeInsets.only(top: 10, bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: AppColors.primary5,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.calendarClock,
                          size: 36,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Care Routine in Preparation',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your assigned care steps will appear here when they are added to your care plan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 18),
                      AppButton(
                        height: 42,
                        text: 'Book Doctor Consultation',
                        icon: const Icon(LucideIcons.calendar, size: 16),
                        variant: AppButtonVariant.outlined,
                        foregroundColor: AppColors.primary,
                        borderColor: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        onPressed: () =>
                            context.push(RouteNames.clinicAppointment),
                      ),
                    ],
                  ),
                )
              else
                ...state.routineTasks.map((task) {
                  final isDone = task.isCompleted;
                  final isSkipped = task.isSkipped;

                  Color tagBg;
                  Color tagColor;
                  if (task.category.contains('Topical')) {
                    tagBg = AppColors.primary5;
                    tagColor = AppColors.primary;
                  } else if (task.category.contains('Supplement')) {
                    tagBg = const Color(0xFFECFDF5);
                    tagColor = const Color(0xFF059669);
                  } else {
                    tagBg = const Color(0xFFFFF7ED);
                    tagColor = const Color(0xFFEA580C);
                  }

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: isDone ? const Color(0xFFFAFAFA) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDone
                            ? const Color(0xFF10B981).withValues(alpha: 0.3)
                            : AppColors.border,
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDone
                              ? Colors.transparent
                              : AppColors.primary.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        context.read<CareCubit>().toggleRoutineTask(task.id);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(10).copyWith(right: 0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 20,
                              height: 20,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDone
                                    ? const Color(0xFF10B981)
                                    : Colors.white,
                                border: Border.all(
                                  color: isDone
                                      ? const Color(0xFF10B981)
                                      : AppColors.border,
                                  width: 2,
                                ),
                              ),
                              child: isDone
                                  ? const Icon(
                                      LucideIcons.check,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tagBg,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          task.category,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: tagColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '· ${task.timeOfDay}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    task.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isDone
                                          ? AppColors.textSecondary
                                          : AppColors.primaryDark,
                                      decoration: isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    task.subtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.secondaryDark,
                                      height: 1.35,
                                    ),
                                  ),
                                  if (isSkipped) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      task.skipReason.isEmpty
                                          ? 'Skipped today'
                                          : 'Skipped today · ${task.skipReason}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Care step options',
                              onSelected: (action) {
                                if (action == 'skip') {
                                  _showSkipReasonDialog(context, task.id);
                                } else if (action == 'undo_skip') {
                                  context.read<CareCubit>().toggleRoutineTask(
                                    task.id,
                                  );
                                }
                              },
                              itemBuilder: (context) => [
                                if (!isSkipped)
                                  const PopupMenuItem(
                                    value: 'skip',
                                    child: Text('Skip for today'),
                                  )
                                else
                                  const PopupMenuItem(
                                    value: 'undo_skip',
                                    child: Text('Mark complete'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () => AddRoutineTaskBottomSheet.show(context),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Add Another Care Step'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _showSkipReasonDialog(BuildContext context, String taskId) async {
  var note = '';
  final reason = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Skip this step today?'),
      content: TextField(
        maxLength: 240,
        maxLines: 2,
        onChanged: (value) => note = value,
        decoration: const InputDecoration(
          hintText: 'Why? (optional)',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, note.trim()),
          child: const Text('Skip today'),
        ),
      ],
    ),
  );
  if (reason == null || !context.mounted) return;
  await context.read<CareCubit>().skipRoutineTask(taskId, reason: reason);
}

Future<void> _showSymptomCheckIn(BuildContext context) async {
  final result =
      await showAppleBottomSheet<
        ({List<String> symptoms, String severity, String note})
      >(
        context,
        isScrollControlled: true,
        builder: (sheetContext) => const _SymptomCheckInBottomSheet(),
      );
  if (result == null || !context.mounted) return;
  final needsClinic = await context.read<CareCubit>().logSymptoms(
    symptoms: result.symptoms,
    severity: result.severity,
    note: result.note,
  );
  if (!context.mounted) return;
  if (needsClinic) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Please contact the clinic'),
        content: const Text(
          'These symptoms should be reviewed by a clinician. We have not made a diagnosis or changed your care plan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              WhatsAppLauncher.launch(
                message: 'Hello, I am reporting symptoms from my Dr. Hair daily routine check-in and would like clinical guidance.',
              );
            },
            child: const Text('Contact clinic'),
          ),
        ],
      ),
    );
  } else {
    AppToast.showSuccess(
      context,
      context.read<CareCubit>().state.isCareEventSyncPending
          ? 'Saved on this device. It will sync when you are online.'
          : 'Symptom check-in saved.',
    );
  }
}

class _SymptomCheckInBottomSheet extends StatefulWidget {
  const _SymptomCheckInBottomSheet();

  @override
  State<_SymptomCheckInBottomSheet> createState() =>
      _SymptomCheckInBottomSheetState();
}

class _SymptomCheckInBottomSheetState
    extends State<_SymptomCheckInBottomSheet> {
  static const Map<String, ({String label, IconData icon})> _symptomMetadata = {
    'itching': (label: 'Itching', icon: LucideIcons.hand),
    'pain': (label: 'Pain', icon: LucideIcons.alertCircle),
    'burning': (label: 'Burning', icon: LucideIcons.flame),
    'redness': (label: 'Redness', icon: LucideIcons.shieldAlert),
    'sores': (label: 'Sores or open areas', icon: LucideIcons.bandage),
    'increased_shedding': (
      label: 'Increased shedding',
      icon: LucideIcons.sparkles,
    ),
    'other': (label: 'Other', icon: LucideIcons.helpCircle),
  };

  final Set<String> _selected = {};
  String _severity = 'mild';
  String _note = '';

  static const List<({String key, String label, Color color})> _severities = [
    (key: 'mild', label: 'Mild', color: Color(0xFF10B981)),
    (key: 'moderate', label: 'Moderate', color: Color(0xFFF59E0B)),
    (key: 'severe', label: 'Severe', color: Color(0xFFEF4444)),
  ];

  Widget _buildSlideableSeverityControl() {
    final selectedIndex = _severities.indexWhere((s) => s.key == _severity);
    final activeIndex = selectedIndex >= 0 ? selectedIndex : 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 4.0;
        final totalWidth = constraints.maxWidth;
        final innerWidth = totalWidth - (padding * 2);
        final segmentWidth = innerWidth / _severities.length;

        return GestureDetector(
          onHorizontalDragUpdate: (details) {
            final localX = (details.localPosition.dx - padding).clamp(
              0.0,
              innerWidth - 1,
            );
            final newIndex = (localX / segmentWidth).floor().clamp(
              0,
              _severities.length - 1,
            );
            final targetKey = _severities[newIndex].key;
            if (targetKey != _severity) {
              HapticFeedback.selectionClick();
              setState(() => _severity = targetKey);
            }
          },
          child: Container(
            height: 44,
            padding: const EdgeInsets.all(padding),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              children: [
                // Sliding indicator thumb
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.fastOutSlowIn,
                  left: activeIndex * segmentWidth,
                  top: 0,
                  bottom: 0,
                  width: segmentWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 1,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                ),

                // Labels layer
                Row(
                  children: _severities.map((item) {
                    final isSelected = _severity == item.key;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _severity = item.key);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? item.color
                                      : const Color(0xFF94A3B8),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.primaryDark
                                      : const Color(0xFF64748B),
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // iOS Apple-style subtle drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: const Color(0xFFFEE2E2)),
                      ),
                      child: const Center(
                        child: Icon(
                          LucideIcons.activity,
                          color: Color(0xFFEF4444),
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Symptom check-in',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                              letterSpacing: -0.4,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Track scalp changes for clinical guidance',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: 16,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

              // Scrollable Options List
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section 1: Symptom Chips
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'What are you experiencing?',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                              letterSpacing: -0.2,
                            ),
                          ),
                          AnimatedOpacity(
                            opacity: _selected.isNotEmpty ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 180),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary5,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${_selected.length} selected',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Symptom Selection Cards
                      ..._symptomMetadata.entries.map((item) {
                        final isSelected = _selected.contains(item.key);
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Material(
                            color: isSelected
                                ? AppColors.primary5
                                : const Color(0xFFF8FAFC),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: const Color(0xFFE2E8F0),
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: CheckboxListTile(
                              dense: true,
                              visualDensity: const VisualDensity(
                                horizontal: -2,
                                vertical: -2,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              secondary: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary.withValues(
                                          alpha: 0.12,
                                        )
                                      : const Color(0xFFE2E8F0)
                                            .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  item.value.icon,
                                  size: 16,
                                  color: isSelected
                                      ? AppColors.primary
                                      : const Color(0xFF64748B),
                                ),
                              ),
                              activeColor: AppColors.primary,
                              checkboxShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              title: Text(
                                item.value.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.primaryDark
                                      : const Color(0xFF1E293B),
                                  letterSpacing: -0.1,
                                ),
                              ),
                              value: isSelected,
                              onChanged: (checked) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (checked == true) {
                                    _selected.add(item.key);
                                  } else {
                                    _selected.remove(item.key);
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      }),

                      const SizedBox(height: 14),

                      // Section 2: Severity Segmented Control
                      const Text(
                        'Severity Level',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSlideableSeverityControl(),

                      const SizedBox(height: 14),

                      // Section 3: Notes
                      AppTextFormField(
                        labelText: 'Anything else? (optional)',
                        hintText: 'Describe details, when it started, or products applied...',
                        maxLines: 2,
                        onChanged: (value) => _note = value,
                      ),
                    ],
                  ),
                ),
              ),

              // Sticky Bottom Actions using AppButton
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 20, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: AppButton(
                        text: 'Cancel',
                        variant: AppButtonVariant.outlined,
                        height: 48,
                        borderRadius: BorderRadius.circular(16),
                        borderColor: const Color(0xFFE2E8F0),
                        foregroundColor: const Color(0xFF64748B),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        text: 'Save check-in',
                        variant: AppButtonVariant.filled,
                        height: 48,
                        borderRadius: BorderRadius.circular(16),
                        icon: const Icon(
                          LucideIcons.check,
                          size: 18,
                          color: Colors.white,
                        ),
                        isDisabled: _selected.isEmpty,
                        onPressed: _selected.isEmpty
                            ? null
                            : () {
                                HapticFeedback.mediumImpact();
                                Navigator.pop(context, (
                                  symptoms: _selected.toList(),
                                  severity: _severity,
                                  note: _note.trim(),
                                ));
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
