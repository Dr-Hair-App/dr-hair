import 'dart:io';
import 'dart:ui' as ui;

import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/hair_test/presentation/views/hair_test_view.dart';
import 'package:dr_hair/features/treatment/data/patient_clinical_api.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeClinicalApi extends PatientClinicalApi {
  FakeClinicalApi(this.photo);
  final String photo;
  @override
  Future<Map<String, dynamic>> getClinicalRecord(String accessToken) async => {
    'assessments': [
      {
        'reference_no': 'TEST-ASSESSMENT',
        'status': 'submitted',
        'created_at': '2026-11-01T09:00:00Z',
        'scalp_photos': [
          {'angle': 'front', 'url': photo},
        ],
        'ai_assessment': {'is_available': true, 'summary': 'Test result'},
      },
    ],
    'reports': [],
    'care_plans': [],
  };
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'retest is blank, resumes saved answers, and opens photo history',
    (tester) async {
      final dir = await Directory.systemTemp.createTemp('assessment-flow-');
      final photo = File('${dir.path}/photo.png');
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawColor(const ui.Color(0xff888888), ui.BlendMode.src);
      final image = await recorder.endRecording().toImage(8, 8);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await photo.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
      final cubit = HairTestCubit(
        cache: AppLocalCache.inMemory(),
        clinicalApi: FakeClinicalApi(photo.path),
      );
      await cubit.bindPatient(
        'synthetic-patient',
        sessionToken: 'synthetic-token',
      );
      cubit.startRetest();
      expect(cubit.state.photos, isEmpty);
      expect(cubit.state.primaryConcern, isNull);
      cubit.selectPrimaryConcern('Not sure');
      await cubit.nextStep();
      cubit.cancelRetest();
      final router = GoRouter(
        initialLocation: '/hair-test',
        routes: [
          GoRoute(
            path: '/hair-test',
            builder: (_, _) => HairTestView(cubit: cubit),
          ),
        ],
      );
      await tester.pumpWidget(
        BlocProvider<HairTestCubit>.value(
          value: cubit,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Continue assessment'), findsOneWidget);
      await tester.tap(find.text('Continue assessment'));
      await tester.pumpAndSettle();
      expect(cubit.state.currentStep, 1);
      expect(cubit.state.primaryConcern, 'Not sure');
      cubit.cancelRetest();
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text('More photos')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('More photos'));
      await tester.pumpAndSettle();
      expect(find.text('Assessment photo history'), findsOneWidget);
      expect(find.textContaining('1 Nov 2026'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      await cubit.close();
      await dir.delete(recursive: true);
    },
  );
}
