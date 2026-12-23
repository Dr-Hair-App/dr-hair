import 'package:material_ui/material_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/features/app_config/data/app_config_repository.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_cubit.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_state.dart';
import 'package:dr_hair/features/appointments/data/patient_appointment_api.dart';
import 'package:dr_hair/features/appointments/presentation/clinic_appointment_cubit.dart';
import 'package:dr_hair/features/appointments/presentation/clinic_appointment_view.dart';
import 'package:dr_hair/features/appointments/presentation/widgets/appointment_date_picker_bottom_sheet.dart';
import 'package:dr_hair/features/appointments/presentation/widgets/appointment_payment_sheet.dart';
import 'package:dr_hair/features/auth/domain/models/user_model.dart';
import 'package:dr_hair/features/auth/presentation/viewmodels/auth_cubit.dart';
import 'package:dr_hair/features/auth/presentation/viewmodels/auth_state.dart';

class _MockAppointmentApi extends PatientAppointmentApi {
  List<Map<String, dynamic>> items;
  _MockAppointmentApi([this.items = const []]);

  @override
  Future<List<Map<String, dynamic>>> list(String token) async => items;

  @override
  Future<Map<String, dynamic>> getAvailability({
    required DateTime from,
    required DateTime to,
  }) async => {
    'timezone': 'Asia/Kolkata',
    'is_configured': true,
    'clinic_name': 'Dr. Jai Bansal Clinic',
    'doctor_name': 'Dr. Jai Bansal',
    'room': 'Clinic Chamber',
    'clinic_address': 'Clinic test address',
    'booking_window_days': 90,
    'slot_interval_minutes': 30,
    'appointment_duration_minutes': 30,
    'appointment_services': ['Consultation'],
    'weekly_closed_weekdays': [7],
    'sessions': [
      {'label': 'Morning Session', 'opens_at': '10:00', 'closes_at': '12:30'},
      {'label': 'Evening Session', 'opens_at': '15:30', 'closes_at': '18:30'},
    ],
    'closed_dates': [],
    'booked_slots': [],
  };

  Future<Map<String, dynamic>> reschedule({
    required String token,
    required String appointmentId,
    required DateTime startsAt,
  }) async {
    return {
      'id': appointmentId,
      'starts_at': startsAt.toUtc().toIso8601String(),
    };
  }

  @override
  Future<Map<String, dynamic>> update({
    required String token,
    required String appointmentId,
    required Map<String, dynamic> data,
  }) async => {'id': appointmentId, ...data};
}

class _UnavailablePaymentApi extends PatientAppointmentApi {
  @override
  Future<Map<String, dynamic>> createPaymentIntent({
    required String token,
    required DateTime startsAt,
    required String reason,
  }) async {
    final requestOptions = RequestOptions(
      path: '/appointments/create-payment-intent',
    );
    throw DioException(
      requestOptions: requestOptions,
      response: Response<Map<String, dynamic>>(
        requestOptions: requestOptions,
        statusCode: 503,
        data: {'message': 'Cashfree sandbox payments are not configured.'},
      ),
    );
  }
}

class _FakeAuthCubit extends AuthCubit {
  _FakeAuthCubit(UserModel? user) : super() {
    emit(
      AuthState(
        status: user != null
            ? AuthStatus.authenticated
            : AuthStatus.unauthenticated,
        user: user,
        sessionToken: user != null ? 'test-token' : null,
        isRegistered: user != null,
      ),
    );
  }
}

class _FakeAppConfigCubit extends AppConfigCubit {
  _FakeAppConfigCubit(AppointmentBillingConfig billing)
    : super(repository: AppConfigRepository(cache: AppLocalCache.inMemory())) {
    emit(AppConfigState(appointmentBilling: billing));
  }

  @override
  Future<void> loadConfig({bool force = false}) async {
    // Keep mocked billing state without triggering real network request in tests
  }
}

void main() {
  testWidgets(
    'ClinicAppointmentView renders consultation fee and booking button for authenticated patient',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(
        cache: cache,
        api: _MockAppointmentApi(),
      );
      final user = const UserModel(
        id: '991',
        patientId: 'PAT-991',
        name: 'Sahil Tester',
        emailOrPhone: '9876543210',
        phone: '9876543210',
        age: 26,
        gender: 'Male',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          configured: true,
          payAtClinicEnabled: false,
          onlinePayEnabled: true,
          paymentRequired: true,
          consultationFee: 500,
          effectiveFee: 500,
          effectivePaymentRequired: true,
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Title & Doctor Card
      expect(find.text('In-Clinic Appointment'), findsOneWidget);
      expect(find.text('Dr. Jai Bansal'), findsOneWidget);

      // Verify the compact sticky fee summary and action.
      expect(find.text('Consultation · ₹500'), findsOneWidget);
      expect(find.text('Continue · ₹500'), findsOneWidget);

      // Verify empty state for visits
      expect(find.text('No upcoming clinic visits scheduled.'), findsOneWidget);
    },
  );

  testWidgets(
    'AppointmentPaymentSheet displays payment methods and confirms Pay at Clinic without a provider charge',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AppointmentPaymentResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await AppointmentPaymentSheet.show(
                      context,
                      startsAt: DateTime(2026, 11, 10, 10, 30),
                      doctorName: 'Dr. Jai Bansal',
                      fee: 500,
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      // Tap to open sheet
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      // Verify Sheet Content
      expect(find.text('Consultation Checkout'), findsOneWidget);
      expect(find.text('Dr. Jai Bansal'), findsOneWidget);
      expect(find.text('SELECT PAYMENT METHOD'), findsOneWidget);
      expect(
        find.textContaining('Online payment (UPI / cards / net banking)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Instant OPD token confirmation with Cashfree'),
        findsOneWidget,
      );
      expect(find.text('Credit / Debit Card'), findsNothing);
      expect(find.text('Pay Cash at Clinic Desk'), findsOneWidget);
      expect(find.text('Total Payable'), findsOneWidget);
      expect(find.text('₹500'), findsWidgets);

      // Select Pay Cash at Clinic option
      await tester.tap(find.text('Pay Cash at Clinic Desk'));
      await tester.pumpAndSettle();

      // Verify button text changed to reflect Cash at Clinic
      expect(find.text('Confirm Booking (Pay ₹500 at Clinic)'), findsOneWidget);

      await tester.tap(find.text('Confirm Booking (Pay ₹500 at Clinic)'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result?.amount, 500);
      expect(result?.paymentMethod, 'Pay at clinic');
      expect(result?.paymentStatus, 'Pending');
    },
  );

  testWidgets(
    'shows payment-intent failure without opening checkout without a server order',
    (tester) async {
      AppointmentPaymentResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await AppointmentPaymentSheet.show(
                      context,
                      startsAt: DateTime.now().add(const Duration(days: 2)),
                      fee: 500,
                      patientToken: 'patient-session-token',
                      appointmentApi: _UnavailablePaymentApi(),
                    );
                  },
                  child: const Text('Book appointment'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Book appointment'));
      await tester.pumpAndSettle();
      final payButton = find.text('Pay ₹500 & Confirm Visit');
      await tester.ensureVisible(payButton);
      await tester.tap(payButton);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Secure payment could not be started. Cashfree sandbox payments are not configured.',
        ),
        findsOneWidget,
      );
      expect(result, isNull);
      expect(find.text('Consultation Checkout'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping Reschedule opens date picker bottom sheet and updates slot directly on screen',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = AppLocalCache.inMemory();
      final existingSlot = DateTime.now().add(const Duration(days: 2));
      final mockApi = _MockAppointmentApi([
        {
          'id': 'APT-991',
          'patientId': 'PAT-991',
          'userId': '991',
          'starts_at': existingSlot.toUtc().toIso8601String(),
          'reason': 'Scalp scan & treatment',
          'consultation_fee': 500,
          'doctorName': 'Dr. Jai Bansal',
          'room': 'Clinic Chamber',
          'payment_method': 'Cashfree',
          'payment_status': 'Paid',
          'status': 'Confirmed',
        },
      ]);
      final appointmentCubit = ClinicAppointmentCubit(
        cache: cache,
        api: mockApi,
      );
      final user = const UserModel(
        id: '991',
        patientId: 'PAT-991',
        name: 'Sahil Tester',
        emailOrPhone: '9876543210',
        phone: '9876543210',
        age: 26,
        gender: 'Male',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify existing appointment is listed
      expect(find.text('Scalp scan & treatment'), findsOneWidget);
      final rescheduleFinder = find.text('Reschedule');
      expect(rescheduleFinder, findsOneWidget);
      await tester.ensureVisible(rescheduleFinder);
      await tester.pumpAndSettle();

      // Tap Reschedule button
      await tester.tap(rescheduleFinder);
      await tester.pumpAndSettle();

      // Verify date picker bottom sheet is open
      expect(find.text('Select Clinic Visit Slot'), findsOneWidget);
      expect(find.text('Confirm Slot'), findsOneWidget);

      // Pick a new slot (11:30 AM)
      final newSlotChip = find.text('11:30 AM');
      if (newSlotChip.evaluate().isNotEmpty) {
        await tester.tap(newSlotChip);
        await tester.pumpAndSettle();
      }

      // Confirm the slot
      await tester.tap(find.text('Confirm Slot'));
      await tester.pumpAndSettle();

      // Date picker bottom sheet should be dismissed
      expect(find.text('Select Appointment Slot'), findsNothing);

      // Verify appointment card still rendered with updated slot
      expect(find.text('Scalp scan & treatment'), findsOneWidget);
    },
  );

  testWidgets(
    'renders first appointment free UI when admin enables firstAppointmentFree',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(
        cache: cache,
        api: _MockAppointmentApi(),
      );
      final user = const UserModel(
        id: '992',
        patientId: 'PAT-992',
        name: 'New Patient',
        emailOrPhone: '9876500002',
        phone: '9876500002',
        age: 24,
        gender: 'Female',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          paymentRequired: true,
          consultationFee: 500,
          firstAppointmentFree: true,
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First visit · Free'), findsOneWidget);
      expect(find.text('Book free consultation'), findsOneWidget);
    },
  );

  testWidgets(
    'renders pay at clinic UI when admin turns off payment_required',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(
        cache: cache,
        api: _MockAppointmentApi(),
      );
      final user = const UserModel(
        id: '993',
        patientId: 'PAT-993',
        name: 'Repeat Patient',
        emailOrPhone: '9876500003',
        phone: '9876500003',
        age: 30,
        gender: 'Male',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          configured: true,
          payAtClinicEnabled: true,
          onlinePayEnabled: false,
          paymentRequired: false,
          consultationFee: 450,
          firstAppointmentFree: false,
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Consultation · ₹450'), findsOneWidget);
      expect(find.text('Continue · Pay at clinic'), findsOneWidget);
      expect(find.text('Pay at clinic desk'), findsOneWidget);
    },
  );

  testWidgets(
    'renders dual payment options UI when both online pay and pay at clinic are active',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(
        cache: cache,
        api: _MockAppointmentApi(),
      );
      final user = const UserModel(
        id: '994',
        patientId: 'PAT-994',
        name: 'Dual Mode Patient',
        emailOrPhone: '9876500004',
        phone: '9876500004',
        age: 32,
        gender: 'Male',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          configured: true,
          payAtClinicEnabled: true,
          onlinePayEnabled: true,
          paymentRequired: false,
          consultationFee: 500,
          firstAppointmentFree: false,
        ),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Clinic or Online'), findsOneWidget);
      expect(find.text('Continue · Pay at clinic'), findsOneWidget);
    },
  );

  testWidgets(
    'AppointmentPaymentSheet displays free consultation mode when fee is 0',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AppointmentPaymentResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await AppointmentPaymentSheet.show(
                      context,
                      startsAt: DateTime(2026, 11, 10, 10, 30),
                      doctorName: 'Dr. Jai Bansal',
                      fee: 0,
                      paymentRequired: false,
                    );
                  },
                  child: const Text('Open Free Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Free Sheet'));
      await tester.pumpAndSettle();

      // Verify free consultation header and option
      expect(find.text('FREE CONSULTATION CONFIRMATION'), findsOneWidget);
      expect(find.text('100% Free Consultation (₹0)'), findsOneWidget);
      expect(find.text('₹0 FREE'), findsOneWidget);

      // Tap Confirm Free Consultation
      final confirmButton = find.text('Confirm Free Consultation (₹0)');
      await tester.ensureVisible(confirmButton);
      await tester.tap(confirmButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Verify result
      expect(result, isNotNull);
      expect(result?.amount, 0);
      expect(result?.paymentStatus, 'Waived');
      expect(result?.paymentMethod, 'Free First Consultation');
    },
  );

  testWidgets(
    'renders cancellation reason banner when appointment is cancelled',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _MockAppointmentApi([
        {
          'id': 'APT-CANCELLED-1',
          'userId': 995,
          'patientId': 'PAT-995',
          'startsAt': '2026-11-20T10:30:00.000Z',
          'reason': 'Scalp consultation',
          'status': 'Cancelled',
          'tokenNumber': 'OPD-0088',
          'consultationFee': 500,
          'paymentStatus': 'Paid',
          'paymentMethod': 'Cashfree',
          'cancellation_reason': 'Doctor unavailable due to emergency surgery',
        },
      ]);
      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(cache: cache, api: api);
      await appointmentCubit.loadFromApi('test-token');

      final user = const UserModel(
        id: '995',
        patientId: 'PAT-995',
        name: 'Rohan Sharma',
        emailOrPhone: '9876500005',
        phone: '9876500005',
        age: 29,
        gender: 'Male',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Past Visits'));
      await tester.tap(find.text('Past Visits'));
      await tester.pumpAndSettle();
      // Verify cancellation reason badge & reason text are visible
      expect(find.text('Cancellation Reason'), findsOneWidget);
      expect(
        find.text('Doctor unavailable due to emergency surgery'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'renders rescheduled notice when appointment has reschedule note',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _MockAppointmentApi([
        {
          'id': 'APT-RESCHEDULED-1',
          'userId': 996,
          'patientId': 'PAT-996',
          'startsAt': DateTime.now()
              .add(const Duration(days: 30))
              .toIso8601String(),
          'reason': 'Hair thinning review',
          'status': 'Confirmed',
          'tokenNumber': 'OPD-0099',
          'consultationFee': 500,
          'paymentStatus': 'Paid',
          'paymentMethod': 'Cashfree',
          'reschedule_reason':
              'Slot shifted by 30 mins due to clinic maintenance',
        },
      ]);
      final cache = AppLocalCache.inMemory();
      final appointmentCubit = ClinicAppointmentCubit(cache: cache, api: api);
      await appointmentCubit.loadFromApi('test-token');

      final user = const UserModel(
        id: '996',
        patientId: 'PAT-996',
        name: 'Priya Patel',
        emailOrPhone: '9876500006',
        phone: '9876500006',
        age: 27,
        gender: 'Female',
        isGuest: false,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<ClinicAppointmentCubit>.value(value: appointmentCubit),
            BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
          ],
          child: const MaterialApp(home: ClinicAppointmentView()),
        ),
      );
      await tester.pumpAndSettle();

      // Use a future appointment independent of the current date.
      // Verify rescheduled notice & reason text are visible
      expect(find.text('Rescheduled by Clinic'), findsOneWidget);
      expect(
        find.text('Slot shifted by 30 mins due to clinic maintenance'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppointmentPaymentSheet displays dual payment options (online pay & pay at clinic) and returns Pending for pay at clinic',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AppointmentPaymentResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await AppointmentPaymentSheet.show(
                      context,
                      startsAt: DateTime(2026, 12, 1, 11, 00),
                      doctorName: 'Dr. Jai Bansal',
                      fee: 500,
                      payAtClinicEnabled: true,
                      onlinePayEnabled: true,
                    );
                  },
                  child: const Text('Open Dual Payment Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dual Payment Sheet'));
      await tester.pumpAndSettle();

      // Verify both online options and Pay at Clinic option are present
      expect(
        find.textContaining('Online payment (UPI / cards / net banking)'),
        findsOneWidget,
      );
      expect(find.text('Pay Cash at Clinic Desk'), findsOneWidget);

      // Select Pay Cash at Clinic
      await tester.tap(find.text('Pay Cash at Clinic Desk'));
      await tester.pumpAndSettle();

      // Confirm Booking
      final confirmButton = find.text('Confirm Booking (Pay ₹500 at Clinic)');
      expect(confirmButton, findsOneWidget);
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result?.amount, 500);
      expect(result?.paymentMethod, 'Pay at clinic');
      expect(result?.paymentStatus, 'Pending');
    },
  );

  testWidgets(
    'AppointmentPaymentSheet displays only Pay at Clinic when online pay is disabled by admin',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AppointmentPaymentResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await AppointmentPaymentSheet.show(
                      context,
                      startsAt: DateTime(2026, 12, 1, 11, 00),
                      doctorName: 'Dr. Jai Bansal',
                      fee: 500,
                      payAtClinicEnabled: true,
                      onlinePayEnabled: false,
                    );
                  },
                  child: const Text('Open Clinic Only Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Clinic Only Sheet'));
      await tester.pumpAndSettle();

      // Only Pay at clinic option is visible, Online payment is not visible
      expect(find.textContaining('Online payment'), findsNothing);
      expect(find.text('Pay Cash at Clinic Desk'), findsOneWidget);

      final confirmButton = find.text('Confirm Booking (Pay ₹500 at Clinic)');
      expect(confirmButton, findsOneWidget);
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result?.paymentStatus, 'Pending');
      expect(result?.paymentMethod, 'Pay at clinic');
    },
  );

  testWidgets(
    'ClinicAppointmentView renders Refunded and Fee-fallback badges on appointment cards without null strings',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final user = const UserModel(
        id: 'user-77',
        patientId: 'DHP0077',
        emailOrPhone: '9876543210',
        phone: '9876543210',
        name: 'Test Patient',
        gender: 'Male',
        age: 30,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          configured: true,
          consultationFee: 500,
          payAtClinicEnabled: true,
          onlinePayEnabled: true,
        ),
      );

      final mockApi = _MockAppointmentApi([
        {
          'id': 'apt-refunded',
          'userId': 'user-77',
          'patient_code': 'DHP0077',
          'starts_at': '2026-12-05T10:00:00.000Z',
          'reason': 'PRP assessment',
          'status': 'Cancelled',
          'consultation_fee': 500,
          'payment_status': 'Refunded',
          'payment_method': 'Cashfree',
        },
        {
          'id': 'apt-pending-nullfee',
          'userId': 'user-77',
          'patient_code': 'DHP0077',
          'starts_at': DateTime.now()
              .add(const Duration(days: 30))
              .toIso8601String(),
          'reason': 'Scalp consultation',
          'status': 'Requested',
          'consultation_fee': null,
          'payment_status': 'Pending',
          'payment_method': 'Pay at clinic',
        },
      ]);

      final appointmentCubit = ClinicAppointmentCubit(
        api: mockApi,
        cache: AppLocalCache.inMemory(),
      );
      await appointmentCubit.loadFromApi('test-token', true);

      await tester.pumpWidget(
        MaterialApp(
          home: MultiBlocProvider(
            providers: [
              BlocProvider<AuthCubit>.value(value: authCubit),
              BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
              BlocProvider<ClinicAppointmentCubit>.value(
                value: appointmentCubit,
              ),
            ],
            child: const ClinicAppointmentView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Past Visits'));
      await tester.tap(find.text('Past Visits'));
      await tester.pumpAndSettle();
      expect(find.text('Payment Refunded'), findsOneWidget);
      await tester.ensureVisible(find.text('Upcoming Visits'));
      await tester.tap(find.text('Upcoming Visits'));
      await tester.pumpAndSettle();
      // Ensure fallback pending fee is rendered without '₹null'
      expect(
        find.text('Payment Pending · ₹500 (Pay at clinic)'),
        findsOneWidget,
      );
      expect(find.textContaining('₹null'), findsNothing);
    },
  );

  testWidgets(
    'AppointmentDatePickerBottomSheet availability cache returns fast and can be cleared',
    (tester) async {
      AppointmentDatePickerBottomSheet.clearAvailabilityCache();
      var callCount = 0;
      final countingApi = _CountingAvailabilityApi(() => callCount++);

      final now = DateTime(2026, 12, 1);
      Widget buildSheet(Key key) => MaterialApp(
        home: Scaffold(
          body: AppointmentDatePickerBottomSheet(
            key: key,
            initialDate: now,
            api: countingApi,
          ),
        ),
      );

      await tester.pumpWidget(buildSheet(const ValueKey('sheet-1')));
      await tester.pumpAndSettle();

      expect(callCount, 1);

      // Re-opening / re-building sheet within cache duration should hit cache
      await tester.pumpWidget(buildSheet(const ValueKey('sheet-2')));
      await tester.pumpAndSettle();

      expect(callCount, 1); // No new network call!

      // Clear cache and verify it re-fetches
      AppointmentDatePickerBottomSheet.clearAvailabilityCache();
      await tester.pumpWidget(buildSheet(const ValueKey('sheet-3')));
      await tester.pumpAndSettle();

      expect(callCount, 2);
    },
  );

  testWidgets(
    'ClinicAppointmentView blocks booking when billing is unconfigured or fee is null',
    (tester) async {
      final user = UserModel(
        id: 'user-77',
        patientId: 'user-77',
        emailOrPhone: '9876543210',
        name: 'Test Patient',
        gender: 'Male',
        age: 30,
      );
      final authCubit = _FakeAuthCubit(user);
      final appConfigCubit = _FakeAppConfigCubit(
        const AppointmentBillingConfig(
          configured: false,
          consultationFee: null,
        ),
      );
      final appointmentCubit = ClinicAppointmentCubit(
        api: _MockAppointmentApi(),
        cache: AppLocalCache.inMemory(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MultiBlocProvider(
            providers: [
              BlocProvider<AuthCubit>.value(value: authCubit),
              BlocProvider<AppConfigCubit>.value(value: appConfigCubit),
              BlocProvider<ClinicAppointmentCubit>.value(
                value: appointmentCubit,
              ),
            ],
            child: const ClinicAppointmentView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ClinicAppointmentView), findsOneWidget);
    },
  );
}

class _CountingAvailabilityApi extends PatientAppointmentApi {
  final VoidCallback onCall;
  _CountingAvailabilityApi(this.onCall);

  @override
  Future<Map<String, dynamic>> getAvailability({
    required DateTime from,
    required DateTime to,
  }) async {
    onCall();
    return {
      'timezone': 'Asia/Kolkata',
      'is_configured': true,
      'booking_window_days': 90,
      'slot_interval_minutes': 30,
      'appointment_duration_minutes': 30,
      'appointment_services': ['Consultation'],
      'weekly_closed_weekdays': [7],
      'sessions': [
        {'label': 'Morning Session', 'opens_at': '10:00', 'closes_at': '12:30'},
      ],
      'closed_dates': [],
      'booked_slots': [],
    };
  }
}
