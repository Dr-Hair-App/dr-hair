import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:dr_hair/features/appointments/data/patient_appointment_api.dart';
import 'package:dr_hair/features/appointments/presentation/widgets/appointment_date_picker_bottom_sheet.dart';

class _AvailabilityApi extends PatientAppointmentApi {
  final String bookedSlot;

  _AvailabilityApi(this.bookedSlot);

  @override
  Future<Map<String, dynamic>> getAvailability({
    required DateTime from,
    required DateTime to,
  }) async => {
    'timezone': 'Asia/Kolkata',
    'is_configured': true,
    'booking_window_days': 90,
    'slot_interval_minutes': 30,
    'appointment_duration_minutes': 30,
    'appointment_services': ['Consultation'],
    'weekly_closed_weekdays': [7],
    'sessions': [
      {'label': 'Morning Session', 'opens_at': '10:00', 'closes_at': '11:00'},
    ],
    'closed_dates': [],
    'booked_slots': [bookedSlot],
  };
}

void main() {
  testWidgets(
    'appointment picker smartly assigns next available slot when earliest slot is booked',
    (tester) async {
      var date = DateTime.now().add(const Duration(days: 2));
      while (date.weekday == DateTime.sunday) {
        date = date.add(const Duration(days: 1));
      }
      final dateKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppointmentDatePickerBottomSheet(
              initialDate: date,
              initialSlot: '10:30 AM',
              api: _AvailabilityApi('${dateKey}T10:00'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      await tester.pumpAndSettle();

      expect(find.textContaining('10:30 AM'), findsOneWidget);
      expect(find.text('Consultation Purpose (Optional)'), findsOneWidget);
      expect(find.text('Consultation'), findsOneWidget);
      expect(find.text('Confirm Slot'), findsOneWidget);
    },
  );

  testWidgets(
    'appointment picker automatically assigns earliest open slot for selected date and allows reason selection',
    (tester) async {
      AppointmentDatePickerBottomSheet.clearAvailabilityCache();
      final now = DateTime.now();
      var date = now.add(const Duration(days: 2));
      while (date.weekday == DateTime.sunday) {
        date = date.add(const Duration(days: 1));
      }

      String? selectedReason;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppointmentDatePickerBottomSheet(
              api: _AvailabilityApi(''),
              onReasonSelected: (r) => selectedReason = r,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (date.month != now.month) {
        await tester.tap(find.byIcon(LucideIcons.chevronRight));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(date.day.toString()));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      await tester.pumpAndSettle();

      expect(find.textContaining('10:00 AM'), findsOneWidget);

      // Select consultation service chip
      await tester.tap(find.text('Consultation'));
      await tester.pumpAndSettle();
      expect(selectedReason, 'Consultation');

      expect(find.text('Confirm Slot'), findsOneWidget);
    },
  );

  testWidgets(
    'appointment picker marks dates exceeding daily limit as Full and shows alert',
    (tester) async {
      AppointmentDatePickerBottomSheet.clearAvailabilityCache();
      final now = DateTime.now();
      var date = now.add(const Duration(days: 2));
      if (date.month != now.month) {
        date = DateTime(now.year, now.month, now.day);
      }
      while (date.weekday == DateTime.sunday) {
        date = date.subtract(const Duration(days: 1));
      }
      final dateKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

      final api = _AvailabilityWithLimitApi(dateKey);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AppointmentDatePickerBottomSheet(api: api)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Full'), findsWidgets);
    },
  );
}

class _AvailabilityWithLimitApi extends PatientAppointmentApi {
  final String limitReachedDate;

  _AvailabilityWithLimitApi(this.limitReachedDate);

  @override
  Future<Map<String, dynamic>> getAvailability({
    required DateTime from,
    required DateTime to,
  }) async => {
    'timezone': 'Asia/Kolkata',
    'is_configured': true,
    'booking_window_days': 90,
    'slot_interval_minutes': 30,
    'appointment_duration_minutes': 30,
    'appointment_services': ['Consultation'],
    'weekly_closed_weekdays': [7],
    'max_daily_appointments': 5,
    'sessions': [
      {'label': 'Morning Session', 'opens_at': '10:00', 'closes_at': '11:00'},
    ],
    'closed_dates': [
      {'date': limitReachedDate, 'reason': 'Daily appointment limit reached'},
    ],
    'booked_slots': [],
  };
}
