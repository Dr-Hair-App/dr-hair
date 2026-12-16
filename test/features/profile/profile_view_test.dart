import 'package:go_router/go_router.dart';
import 'package:dr_hair/core/routes/route_names.dart';
import 'package:dr_hair/features/app_config/data/app_config_repository.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_cubit.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_state.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_state.dart';
import 'package:dr_hair/features/hair_test/presentation/views/assessment_result_view.dart';
import 'package:dr_hair/features/profile/presentation/views/profile_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDisabledShopConfigRepository extends AppConfigRepository {
  @override
  Map<String, bool> getCachedFeatures() {
    return const {'shop': false, 'clinic_appointment': true, 'routine': true};
  }

  @override
  Future<Map<String, bool>> fetchAppFeatures() async {
    return const {'shop': false, 'clinic_appointment': true, 'routine': true};
  }

  @override
  Future<AppConfigBundle> fetchAppConfig() async => AppConfigBundle(
    features: {'shop': false, 'clinic_appointment': true, 'routine': true},
    appointmentBilling: const AppointmentBillingConfig(),
  );
}

class _MockCompletedHairTestCubit extends HairTestCubit {
  _MockCompletedHairTestCubit() : super() {
    emit(
      const HairTestState(
        isCompleted: true,
        name: 'Sahil',
        age: '23',
        stage: 'Stage 2 - Receding Hairline',
        dandruff: 'Severe Dandruff & Flakes',
      ),
    );
  }
}

void main() {
  testWidgets('Profile opens each rewards route and preserves Back', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: ProfileView()),
        ),
        GoRoute(
          path: RouteNames.rewardsWallet,
          builder: (_, _) => const Scaffold(body: Text('Wallet route')),
        ),
        GoRoute(
          path: RouteNames.referralRewards,
          builder: (_, _) => const Scaffold(body: Text('Referral route')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet route'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refer & Get Gift'));
    await tester.pumpAndSettle();
    expect(find.text('Referral route'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Your profile'), findsOneWidget);
  });

  testWidgets('ProfileView renders patient details and available care flows', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileView()));

    // Patient info
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Sign in to view your patient ID'), findsOneWidget);
    expect(find.text('The tools for your hair health journey'), findsOneWidget);

    // Key drawer sections present in profile, including Assessment result
    expect(find.text('Assessment result'), findsOneWidget);
    expect(
      find.text('Review your assessment answers and summary'),
      findsOneWidget,
    );
    expect(find.text('Treatment plan & reports'), findsOneWidget);
    expect(find.text('Daily routine'), findsOneWidget);
    expect(find.text('Progress journal'), findsOneWidget);
    expect(find.text('Nutrition guide'), findsOneWidget);
    expect(find.text('Care reminders'), findsOneWidget);
    expect(find.text('Clinic appointments'), findsOneWidget);
    expect(find.text('Browse products'), findsOneWidget);
    expect(find.text('My cart'), findsOneWidget);
    expect(find.text('Orders & delivery'), findsOneWidget);
    expect(find.text('Settings & preferences'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.textContaining('App Version'), findsOneWidget);
  });

  testWidgets(
    'AssessmentResultView renders clinical report when assessment completed',
    (tester) async {
      final cubit = _MockCompletedHairTestCubit();
      await tester.pumpWidget(
        BlocProvider<HairTestCubit>.value(
          value: cubit,
          child: const MaterialApp(home: AssessmentResultView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Assessment Report'), findsOneWidget);
      expect(find.text('WHAT YOU SHARED'), findsOneWidget);
      expect(find.textContaining('Dandruff'), findsWidgets);
    },
  );

  testWidgets(
    'AssessmentResultView shows the assessment prompt when no report exists',
    (tester) async {
      final cubit = HairTestCubit();
      await tester.pumpWidget(
        BlocProvider<HairTestCubit>.value(
          value: cubit,
          child: const MaterialApp(home: AssessmentResultView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No Assessment Result Yet'), findsOneWidget);
      expect(find.text('Take Hair Assessment'), findsOneWidget);
      expect(find.text('Preview Sample Report'), findsNothing);
    },
  );

  testWidgets(
    'ProfileView displays Settings & preferences tile with navigation',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileView()));
      await tester.pumpAndSettle();

      // Scroll to find "Settings & preferences"
      final settingsTile = find.text('Settings & preferences');
      await tester.scrollUntilVisible(
        settingsTile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(settingsTile, findsOneWidget);
      expect(
        find.text('Alerts, account info, policies, and deletion'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ProfileView displays Sign out and Settings when shop feature is disabled',
    (tester) async {
      final appConfigCubit = AppConfigCubit(
        repository: _FakeDisabledShopConfigRepository(),
      );

      await tester.pumpWidget(
        BlocProvider<AppConfigCubit>.value(
          value: appConfigCubit,
          child: const MaterialApp(home: ProfileView()),
        ),
      );
      await tester.pumpAndSettle();

      // Orders section should be hidden
      expect(find.text('ORDERS'), findsNothing);
      expect(find.text('Orders & delivery'), findsNothing);
      expect(find.text('My cart'), findsNothing);

      // Scroll to verify Settings & preferences and Sign out are visible
      final signOutFinder = find.text('Sign out');
      await tester.scrollUntilVisible(
        signOutFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Settings & preferences'), findsOneWidget);
      expect(signOutFinder, findsOneWidget);
      expect(find.textContaining('App Version'), findsOneWidget);
    },
  );
}
