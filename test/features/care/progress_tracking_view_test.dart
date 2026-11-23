import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dr_hair/features/auth/presentation/viewmodels/auth_cubit.dart';
import 'package:dr_hair/features/auth/presentation/viewmodels/auth_state.dart';
import 'package:dr_hair/features/care/presentation/views/progress_tracking_view.dart';
import 'package:dr_hair/features/care/presentation/viewmodels/care_cubit.dart';

void main() {
  testWidgets(
    'progress journal explains that signed-out check-ins stay local',
    (tester) async {
      final authCubit = AuthCubit();
      final careCubit = CareCubit();
      addTearDown(authCubit.close);
      addTearDown(careCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<CareCubit>.value(value: careCubit),
          ],
          child: const MaterialApp(home: ProgressTrackingView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Signed-out check-ins stay on this device.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Sample timeline entries are demo data'),
        findsNothing,
      );

      await tester.tap(find.text('Add check-in'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Photos stay on this device until you sign in.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'photo check-in explains signed-in clinic sync without claiming review',
    (tester) async {
      final authCubit = AuthCubit();
      final careCubit = CareCubit();
      authCubit.emit(
        const AuthState(
          status: AuthStatus.authenticated,
          sessionToken: 'test-session',
        ),
      );
      addTearDown(authCubit.close);
      addTearDown(careCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<CareCubit>.value(value: careCubit),
          ],
          child: const MaterialApp(home: ProgressTrackingView()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add check-in'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'Photos sync to your account and are shared with your clinic.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Photos sync to your account and are shared with your clinic. A clinician review appears only after the clinic records one.',
        ),
        findsOneWidget,
      );
    },
  );
}
