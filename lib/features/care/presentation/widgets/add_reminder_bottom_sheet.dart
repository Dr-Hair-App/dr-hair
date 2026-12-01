import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDatePicker, CupertinoDatePickerMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_motion.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/apple_bottom_sheet.dart';
import '../../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../domain/models/care_models.dart';
import '../../data/services/care_notification_service.dart';
import '../viewmodels/care_cubit.dart';

class _ReminderPreset {
  final String title;
  final String treatmentType;
  final TimeOfDay time;
  final List<int> repeatDays;
  final String notes;
  final IconData icon;

  const _ReminderPreset({
    required this.title,
    required this.treatmentType,
    required this.time,
    required this.repeatDays,
    required this.notes,
    required this.icon,
  });
}

/// Reusable bottom sheet for creating or editing hair care regimen reminders
/// with active clinical presets, responsive timing, and direct backend API synchronization.
class AddReminderBottomSheet extends StatefulWidget {
  final CareReminder? reminderToEdit;
  final String? initialTitle;
  final String? initialTreatmentType;
  final TimeOfDay? initialTime;
  final String? initialNotes;
  final List<int>? initialRepeatDays;
  final String? initialReminderId;

  const AddReminderBottomSheet({
    super.key,
    this.reminderToEdit,
    this.initialTitle,
    this.initialTreatmentType,
    this.initialTime,
    this.initialNotes,
    this.initialRepeatDays,
    this.initialReminderId,
  });

  static Future<void> show(
    BuildContext context, {
    CareReminder? reminderToEdit,
    String? initialTitle,
    String? initialTreatmentType,
    TimeOfDay? initialTime,
    String? initialNotes,
    List<int>? initialRepeatDays,
    String? initialReminderId,
  }) {
    final careCubit = context.read<CareCubit>();
    return showAppleBottomSheet(
      context,
      builder: (modalContext) => BlocProvider<CareCubit>.value(
        value: careCubit,
        child: AddReminderBottomSheet(
          reminderToEdit: reminderToEdit,
          initialTitle: initialTitle,
          initialTreatmentType: initialTreatmentType,
          initialTime: initialTime,
          initialNotes: initialNotes,
          initialRepeatDays: initialRepeatDays,
          initialReminderId: initialReminderId,
        ),
      ),
    );
  }

  @override
  State<AddReminderBottomSheet> createState() => _AddReminderBottomSheetState();
}

class _AddReminderBottomSheetState extends State<AddReminderBottomSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late final FocusNode _titleFocus;
  TimeOfDay? _selectedTime;
  late String _treatmentType;
  late List<int> _selectedDays;
  late bool _isEnabled;
  String? _titleError;
  bool _isSaving = false;
  bool _isDeleting = false;

  static const List<_ReminderPreset> _clinicalPresets = [
    _ReminderPreset(
      title: 'Dr. Hair 5% Minoxidil Booster',
      treatmentType: 'Topical Serum',
      time: TimeOfDay(hour: 22, minute: 0),
      repeatDays: [1, 2, 3, 4, 5, 6, 7],
      notes: 'Apply 1ml with dropper evenly on affected areas before bed',
      icon: LucideIcons.droplet,
    ),
    _ReminderPreset(
      title: 'Biotin & DHT Blocker Complex',
      treatmentType: 'Oral Supplement',
      time: TimeOfDay(hour: 9, minute: 0),
      repeatDays: [1, 2, 3, 4, 5, 6, 7],
      notes: '1 tablet after breakfast with a full glass of water',
      icon: LucideIcons.pill,
    ),
    _ReminderPreset(
      title: 'Ketoconazole 2% Scalp Wash',
      treatmentType: 'Medicated Wash',
      time: TimeOfDay(hour: 10, minute: 0),
      repeatDays: [3, 7],
      notes: 'Lather into wet scalp, leave on 5 mins, then rinse thoroughly',
      icon: LucideIcons.waves,
    ),
    _ReminderPreset(
      title: 'Scalp Dermaroller & Massage',
      treatmentType: 'Scalp Massage',
      time: TimeOfDay(hour: 21, minute: 30),
      repeatDays: [1, 3, 5],
      notes: '0.5mm dermaroller or 5 minutes circular fingertip massage',
      icon: LucideIcons.sparkles,
    ),
    _ReminderPreset(
      title: 'Monthly Scalp Progress Photo',
      treatmentType: 'Photo Check-in',
      time: TimeOfDay(hour: 11, minute: 0),
      repeatDays: [1],
      notes: 'Capture front hairline, crown, and top under consistent lighting',
      icon: LucideIcons.camera,
    ),
  ];

  static const List<Map<String, dynamic>> _treatmentTypeMeta = [
    {
      'name': 'Topical Serum',
      'icon': LucideIcons.droplets,
      'color': Color(0xFF1E3A8A),
      'bg': Color(0xFFEFF6FF),
    },
    {
      'name': 'Oral Supplement',
      'icon': LucideIcons.pill,
      'color': Color(0xFF059669),
      'bg': Color(0xFFECFDF5),
    },
    {
      'name': 'Medicated Wash',
      'icon': LucideIcons.waves,
      'color': Color(0xFF0284C7),
      'bg': Color(0xFFF0F9FF),
    },
    {
      'name': 'Scalp Massage',
      'icon': LucideIcons.sparkles,
      'color': Color(0xFFEA580C),
      'bg': Color(0xFFFFF7ED),
    },
    {
      'name': 'Photo Check-in',
      'icon': LucideIcons.camera,
      'color': Color(0xFF7C3AED),
      'bg': Color(0xFFF5F3FF),
    },
    {
      'name': 'Custom Care',
      'icon': LucideIcons.calendarCheck2,
      'color': Color(0xFF4B5563),
      'bg': Color(0xFFF3F4F6),
    },
  ];

  static const List<Map<String, dynamic>> _quickTimeSlots = [
    {
      'label': 'Morning',
      'time': TimeOfDay(hour: 8, minute: 0),
      'icon': LucideIcons.sun,
    },
    {
      'label': 'Afternoon',
      'time': TimeOfDay(hour: 13, minute: 0),
      'icon': LucideIcons.sunMedium,
    },
    {
      'label': 'Evening',
      'time': TimeOfDay(hour: 18, minute: 30),
      'icon': LucideIcons.sunset,
    },
    {
      'label': 'Night',
      'time': TimeOfDay(hour: 22, minute: 0),
      'icon': LucideIcons.moon,
    },
  ];

  static const Map<int, String> _dayLabels = {
    1: 'Mon',
    2: 'Tue',
    3: 'Wed',
    4: 'Thu',
    5: 'Fri',
    6: 'Sat',
    7: 'Sun',
  };

  static const Map<int, String> _fullDayLabels = {
    1: 'Monday',
    2: 'Tuesday',
    3: 'Wednesday',
    4: 'Thursday',
    5: 'Friday',
    6: 'Saturday',
    7: 'Sunday',
  };

  @override
  void initState() {
    super.initState();
    final rem = widget.reminderToEdit;
    _titleController = TextEditingController(
      text: rem?.title ?? widget.initialTitle ?? '',
    );
    _notesController = TextEditingController(
      text: rem?.notes ?? widget.initialNotes ?? '',
    );
    _titleFocus = FocusNode();
    _selectedTime = rem?.time ?? widget.initialTime;
    _treatmentType = rem?.treatmentType ?? widget.initialTreatmentType ?? '';
    _selectedDays = rem != null
        ? List<int>.from(rem.repeatDays)
        : (widget.initialRepeatDays != null
              ? List<int>.from(widget.initialRepeatDays!)
              : <int>[]);
    _isEnabled = rem?.isEnabled ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.reminderToEdit != null;

  void _applyPreset(_ReminderPreset preset) {
    HapticFeedback.lightImpact();
    setState(() {
      _titleController.text = preset.title;
      _treatmentType = preset.treatmentType;
      _selectedTime = preset.time;
      _selectedDays = List<int>.from(preset.repeatDays);
      _notesController.text = preset.notes;
      _titleError = null;
    });
  }

  void _toggleDay(int day) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedDays.contains(day)) {
        if (_selectedDays.length > 1) {
          _selectedDays.remove(day);
        } else {
          AppToast.show(
            context,
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
              content: Text('At least one reminder day must remain selected.'),
            ),
          );
        }
      } else {
        _selectedDays.add(day);
        _selectedDays.sort();
      }
    });
  }

  void _setPresetDays(List<int> days) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDays = List<int>.from(days)..sort();
    });
  }

  String _selectedDaysSummary([List<int>? customDays]) {
    final days = customDays ?? _selectedDays;
    if (days.length == 7) return 'Daily';
    final sorted = List<int>.from(days)..sort();
    if (sorted.isEmpty) return 'Daily';
    if (sorted.length == 5 && sorted.every((d) => d <= 5)) {
      return 'Weekdays';
    }
    if (sorted.length == 2 && sorted.every((d) => d >= 6)) {
      return 'Weekends';
    }
    return sorted.map((d) => _dayLabels[d]).join(', ');
  }

  Future<void> _saveReminder() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      HapticFeedback.mediumImpact();
      setState(() => _titleError = 'Please enter a reminder title');
      _titleFocus.requestFocus();
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final category = _treatmentType.isNotEmpty
        ? _treatmentType
        : 'Care Routine';
    final effectiveDays = _selectedDays.isNotEmpty
        ? _selectedDays
        : const [1, 2, 3, 4, 5, 6, 7];
    final effectiveTime =
        _selectedTime ??
        widget.initialTime ??
        const TimeOfDay(hour: 20, minute: 0);

    final frequency = effectiveDays.length == 7
        ? 'Daily'
        : (effectiveDays.length == 5 && effectiveDays.every((d) => d <= 5)
              ? 'Weekdays'
              : 'Custom');

    final reminder = CareReminder(
      id:
          widget.reminderToEdit?.id ??
          widget.initialReminderId ??
          'rem_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      subtitle: '$category · ${_selectedDaysSummary(effectiveDays)}',
      time: effectiveTime,
      frequency: frequency,
      treatmentType: category,
      repeatDays: effectiveDays,
      isEnabled: _isEnabled,
      notes: _notesController.text.trim(),
    );

    try {
      final auth = context.read<AuthCubit?>()?.state;
      final token = auth?.sessionToken;

      await context.read<CareCubit>().saveReminder(
        reminder,
        sessionToken: token,
      );

      if (mounted) {
        final permissionStatus = context
            .read<CareCubit>()
            .state
            .notificationPermissionStatus;
        final alertScheduled =
            _isEnabled &&
            permissionStatus == NotificationPermissionStatus.granted;
        AppToast.show(
          context,
          SnackBar(
            content: Text(
              !_isEnabled
                  ? 'Care reminder saved.'
                  : alertScheduled
                  ? (_isEditing
                        ? 'Care reminder updated successfully!'
                        : 'Care reminder scheduled successfully!')
                  : 'Care reminder saved. Turn on notifications to receive alerts.',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        AppToast.show(
          context,
          const SnackBar(
            content: Text(
              'Reminder could not be synced. Check your connection and try again.',
            ),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final reminder = widget.reminderToEdit;
    if (reminder == null) return;

    final confirmed = await showAppleBottomSheet<bool>(
      context,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Delete this reminder?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '“${reminder.title}” will be removed from your care schedule and alerts will stop.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: AppColors.secondaryDark,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: 'Keep reminder',
                      variant: AppButtonVariant.outlined,
                      onPressed: () => Navigator.pop(sheetContext, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      height: 44,
                      text: 'Delete reminder',
                      variant: AppButtonVariant.filled,
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    HapticFeedback.mediumImpact();

    try {
      final auth = context.read<AuthCubit?>()?.state;
      final token = auth?.sessionToken;

      await context.read<CareCubit>().deleteReminder(
        reminder.id,
        sessionToken: token,
      );

      if (mounted) {
        AppToast.show(
          context,
          const SnackBar(
            content: Text('Care reminder deleted.'),
            backgroundColor: AppColors.primaryDark,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        AppToast.show(
          context,
          const SnackBar(
            content: Text(
              'Reminder could not be deleted. Check your connection and try again.',
            ),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Future<void> _showCupertinoTimePicker(BuildContext context) async {
    HapticFeedback.lightImpact();
    TimeOfDay tempTime = _selectedTime ?? const TimeOfDay(hour: 20, minute: 0);
    final now = DateTime.now();
    final initialDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      tempTime.hour,
      tempTime.minute,
    );

    await showAppleBottomSheet<void>(
      context,
      builder: (sheetContext) {
        return Material(
          color: Colors.transparent,
          child: Container(
            height: 310,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 20,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 4),
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text(
                          'Select Time',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedTime = tempTime);
                            Navigator.pop(sheetContext);
                          },
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  Expanded(
                    child: CupertinoDatePicker(
                      mode: CupertinoDatePickerMode.time,
                      initialDateTime: initialDateTime,
                      use24hFormat: false,
                      onDateTimeChanged: (DateTime newDateTime) {
                        tempTime = TimeOfDay(
                          hour: newDateTime.hour,
                          minute: newDateTime.minute,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final viewHeight = MediaQuery.of(context).size.height;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(maxHeight: viewHeight * 0.90),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 20,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            builder: (context, animVal, child) {
              return Transform.translate(
                offset: Offset(0, 16 * (1 - animVal)),
                child: Opacity(opacity: animVal, child: child),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primary5,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.bellRing,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _isEditing
                              ? 'Edit Care Reminder'
                              : 'Add Care Reminder',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (_isEditing)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _isDeleting ? null : _confirmDelete,
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFFECACA),
                                ),
                              ),
                              child: _isDeleting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.danger,
                                      ),
                                    )
                                  : const Icon(
                                      LucideIcons.trash2,
                                      color: AppColors.danger,
                                      size: 18,
                                    ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              color: AppColors.textSecondary,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Quick Presets Section (Edge-to-edge scroll with dedicated 20px padding)
                        if (!_isEditing) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.sparkles,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Quick Clinical Suggestions',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: _clinicalPresets.map((preset) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    avatar: Icon(
                                      preset.icon,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    label: Text(
                                      preset.title.length > 24
                                          ? '${preset.title.substring(0, 22)}...'
                                          : preset.title,
                                    ),
                                    labelStyle: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryDark,
                                    ),
                                    backgroundColor: AppColors.primary5,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    onPressed: () => _applyPreset(preset),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 2. Title Field
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: TextField(
                            controller: _titleController,
                            focusNode: _titleFocus,
                            onChanged: (_) {
                              if (_titleError != null) {
                                setState(() => _titleError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'Reminder Title',
                              hintText: 'e.g. Dr. Hair 5% Minoxidil Booster',
                              errorText: _titleError,
                              prefixIcon: const Icon(LucideIcons.tag, size: 18),
                              filled: true,
                              fillColor: AppColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Treatment Category (Animated smooth pills with edge-to-edge scroll)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Treatment / Regimen Category',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: _treatmentTypeMeta.map((meta) {
                              final type = meta['name'] as String;
                              final icon = meta['icon'] as IconData;
                              final isSelected = _treatmentType == type;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: AnimatedScale(
                                  scale: isSelected ? 1.03 : 1.0,
                                  duration: AppMotion.duration(
                                    context,
                                    AppMotion.standard,
                                  ),
                                  curve: AppMotion.easeOut,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          _treatmentType = isSelected
                                              ? ''
                                              : type;
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.primary
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.primary
                                                : const Color(0xFFE2E8F0),
                                            width: isSelected ? 1.5 : 1.0,
                                          ),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: AppColors.primary
                                                        .withValues(
                                                          alpha: 0.28,
                                                        ),
                                                    blurRadius: 8,
                                                    offset: const Offset(0, 3),
                                                  ),
                                                ]
                                              : [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.02,
                                                        ),
                                                    blurRadius: 2,
                                                    offset: const Offset(0, 1),
                                                  ),
                                                ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              icon,
                                              size: 15,
                                              color: isSelected
                                                  ? Colors.white
                                                  : AppColors.textSecondary,
                                            ),
                                            const SizedBox(width: 7),
                                            Text(
                                              type,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: isSelected
                                                    ? Colors.white
                                                    : AppColors.primaryDark,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 4. Scheduled Time & Quick Time Slots
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Scheduled Time',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              InkWell(
                                onTap: () => _showCupertinoTimePicker(context),
                                borderRadius: BorderRadius.circular(6),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    'Pick custom time',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: InkWell(
                            onTap: () => _showCupertinoTimePicker(context),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedTime != null
                                    ? Colors.white
                                    : AppColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _selectedTime != null
                                      ? AppColors.primary200
                                      : AppColors.border,
                                  width: _selectedTime != null ? 1.4 : 1.0,
                                ),
                                boxShadow: _selectedTime != null
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.08,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: _selectedTime != null
                                              ? AppColors.primary.withValues(
                                                  alpha: 0.12,
                                                )
                                              : const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                        ),
                                        child: Icon(
                                          LucideIcons.clock,
                                          size: 18,
                                          color: _selectedTime != null
                                              ? AppColors.primary
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _selectedTime != null
                                                ? _selectedTime!.format(context)
                                                : 'Set reminder time',
                                            style: TextStyle(
                                              fontSize: _selectedTime != null
                                                  ? 17
                                                  : 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: _selectedTime != null
                                                  ? AppColors.primaryDark
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                          if (_selectedTime == null)
                                            const Text(
                                              'Tap to select timing',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textMuted,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary5,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _selectedTime != null
                                              ? 'Change'
                                              : 'Select',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        const Icon(
                                          LucideIcons.chevronRight,
                                          size: 13,
                                          color: AppColors.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: _quickTimeSlots.map((slot) {
                              final time = slot['time'] as TimeOfDay;
                              final label = slot['label'] as String;
                              final icon = slot['icon'] as IconData;
                              final isPicked =
                                  _selectedTime != null &&
                                  _selectedTime!.hour == time.hour &&
                                  _selectedTime!.minute == time.minute;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: AnimatedScale(
                                  scale: isPicked ? 1.03 : 1.0,
                                  duration: AppMotion.duration(
                                    context,
                                    AppMotion.standard,
                                  ),
                                  curve: AppMotion.easeOut,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          _selectedTime = isPicked
                                              ? null
                                              : time;
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isPicked
                                              ? AppColors.primary
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: isPicked
                                                ? AppColors.primary
                                                : const Color(0xFFE2E8F0),
                                            width: isPicked ? 1.5 : 1.0,
                                          ),
                                          boxShadow: isPicked
                                              ? [
                                                  BoxShadow(
                                                    color: AppColors.primary
                                                        .withValues(
                                                          alpha: 0.25,
                                                        ),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ]
                                              : [],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              icon,
                                              size: 13,
                                              color: isPicked
                                                  ? Colors.white
                                                  : AppColors.textSecondary,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              label,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: isPicked
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: isPicked
                                                    ? Colors.white
                                                    : AppColors.primaryDark,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 5. Repeat Days
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Repeat Days',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () =>
                                        _setPresetDays([1, 2, 3, 4, 5, 6, 7]),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _selectedDays.length == 7
                                            ? AppColors.primary.withValues(
                                                alpha: 0.1,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Everyday',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: _selectedDays.length == 7
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: _selectedDays.length == 7
                                              ? AppColors.primary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Text(
                                    ' · ',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () =>
                                        _setPresetDays([1, 2, 3, 4, 5]),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _selectedDays.length == 5 &&
                                                _selectedDays.every(
                                                  (d) => d <= 5,
                                                )
                                            ? AppColors.primary.withValues(
                                                alpha: 0.1,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Weekdays',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight:
                                              _selectedDays.length == 5 &&
                                                  _selectedDays.every(
                                                    (d) => d <= 5,
                                                  )
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color:
                                              _selectedDays.length == 5 &&
                                                  _selectedDays.every(
                                                    (d) => d <= 5,
                                                  )
                                              ? AppColors.primary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Text(
                                    ' · ',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _setPresetDays([1, 3, 5]),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _selectedDays.length == 3 &&
                                                _selectedDays.contains(1) &&
                                                _selectedDays.contains(3) &&
                                                _selectedDays.contains(5)
                                            ? AppColors.primary.withValues(
                                                alpha: 0.1,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Alt Days',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight:
                                              _selectedDays.length == 3 &&
                                                  _selectedDays.contains(1) &&
                                                  _selectedDays.contains(3) &&
                                                  _selectedDays.contains(5)
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color:
                                              _selectedDays.length == 3 &&
                                                  _selectedDays.contains(1) &&
                                                  _selectedDays.contains(3) &&
                                                  _selectedDays.contains(5)
                                              ? AppColors.primary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: List.generate(7, (index) {
                              final dayNumber = index + 1;
                              final isSelected = _selectedDays.contains(
                                dayNumber,
                              );
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: index < 6 ? 6 : 0,
                                  ),
                                  child: Semantics(
                                    label:
                                        '${_fullDayLabels[dayNumber]}, ${isSelected ? "selected" : "not selected"}',
                                    button: true,
                                    child: AnimatedScale(
                                      scale: isSelected ? 1.04 : 1.0,
                                      duration: AppMotion.duration(
                                        context,
                                        AppMotion.standard,
                                      ),
                                      curve: AppMotion.easeOut,
                                      child: InkWell(
                                        onTap: () => _toggleDay(dayNumber),
                                        borderRadius: BorderRadius.circular(10),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? AppColors.primary
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? AppColors.primary
                                                  : AppColors.border,
                                              width: isSelected ? 1.5 : 1.0,
                                            ),
                                            boxShadow: isSelected
                                                ? [
                                                    BoxShadow(
                                                      blurRadius: 4,
                                                      color: AppColors.primary
                                                          .withValues(
                                                            alpha: 0.20,
                                                          ),
                                                      offset: const Offset(
                                                        0,
                                                        2,
                                                      ),
                                                    ),
                                                  ]
                                                : [],
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            _dayLabels[dayNumber]!,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: isSelected
                                                  ? Colors.white
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 6. Notes Field
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: TextField(
                            controller: _notesController,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: 'Optional Dosage / Application Notes',
                              hintText:
                                  'e.g. 1ml onto clean dry scalp before bed',
                              prefixIcon: const Icon(
                                LucideIcons.notepadText,
                                size: 18,
                              ),
                              filled: true,
                              fillColor: AppColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 7. Active Notification Switch
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _isEnabled
                                      ? LucideIcons.bell
                                      : LucideIcons.bellOff,
                                  size: 18,
                                  color: _isEnabled
                                      ? AppColors.primary
                                      : AppColors.textMuted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Active Reminder Alert',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _isEnabled
                                            ? 'Notification alarm scheduled'
                                            : 'Reminder is paused',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.secondaryDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Switch.adaptive(
                                  value: _isEnabled,
                                  activeTrackColor: AppColors.primary,
                                  onChanged: (val) {
                                    HapticFeedback.lightImpact();
                                    setState(() => _isEnabled = val);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Fixed Save button with Loading State
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: AppColors.border, width: 0.5),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        height: 48,
                        text: _isEditing ? 'Update Reminder' : 'Save Reminder',
                        variant: AppButtonVariant.filled,
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        isLoading: _isSaving,
                        icon: const Icon(
                          LucideIcons.check,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: _isSaving ? null : _saveReminder,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
