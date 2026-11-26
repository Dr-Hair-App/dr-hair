import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dr_hair/core/widgets/apple_bottom_sheet.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_state.dart';
import 'package:dr_hair/features/hair_test/presentation/widgets/scalp_photos_gallery_card.dart';
import 'package:dr_hair/features/treatment/data/patient_clinical_api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _HistoryApi extends PatientClinicalApi {
  _HistoryApi(this.record, {this.fail = false});
  final Map<String, dynamic> record;
  bool fail;

  @override
  Future<Map<String, dynamic>> getClinicalRecord(String accessToken) async {
    if (fail) throw StateError('offline');
    return record;
  }
}

class _HistoryCubit extends HairTestCubit {
  _HistoryCubit(this.api) : super(cache: AppLocalCache.inMemory());
  final PatientClinicalApi api;
  @override
  PatientClinicalApi get clinicalApi => api;
  @override
  String? get sessionToken => 'synthetic-token';
}

void main() {
  const state = HairTestState(
    photos: {
      'Front Hairline': 'https://example.test/front.jpg',
      'Back Scalp': 'https://example.test/back.jpg',
      'Crown / Top': 'https://example.test/top.jpg',
    },
  );

  testWidgets(
    'shows all uploaded photos and opens grouped Apple-animated history sheet',
    (tester) async {
      final cubit = _HistoryCubit(
        _HistoryApi({
          'assessments': [
            {
              'status': 'submitted',
              'created_at': '2026-11-24T08:00:00Z',
              'scalp_photos': [
                {'angle': 'front', 'url': 'https://example.test/front.jpg'},
                {'angle': 'top', 'url': 'https://example.test/top.jpg'},
              ],
            },
            {
              'status': 'submitted',
              'created_at': '2026-10-01T08:00:00Z',
              'scalp_photos': [
                {'angle': 'back', 'url': 'https://example.test/older.jpg'},
              ],
            },
          ],
        }),
      );
      await tester.pumpWidget(
        BlocProvider<HairTestCubit>.value(
          value: cubit,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ScalpPhotosGalleryCard(state: state),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Top View'), findsOneWidget);
      expect(find.text('Front Hairline'), findsOneWidget);
      expect(find.text('Back Scalp'), findsOneWidget);
      expect(find.text('3 Photos'), findsOneWidget);
      expect(AppleSheetMotion.isActive, isFalse);
      await tester.tap(find.text('More photos'));
      await tester.pumpAndSettle();
      expect(AppleSheetMotion.isActive, isTrue);
      expect(find.text('Assessment photo history'), findsOneWidget);
      expect(find.text('Front Hairline'), findsAtLeastNWidgets(2));
      expect(find.text('Back Scalp'), findsAtLeastNWidgets(2));
      expect(find.textContaining('24 Nov 2026'), findsOneWidget);
      expect(find.textContaining('1 Oct 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.text('Assessment photo history'))).pop();
      await tester.pumpAndSettle();
      expect(AppleSheetMotion.isActive, isFalse);
      await cubit.close();
    },
  );

  testWidgets('history shows a recoverable error when the request fails', (
    tester,
  ) async {
    final api = _HistoryApi({'assessments': []}, fail: true);
    final cubit = _HistoryCubit(api);
    await tester.pumpWidget(
      BlocProvider<HairTestCubit>.value(
        value: cubit,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ScalpPhotosGalleryCard(state: state),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('More photos'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load photo history.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    api.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No assessment photos found.'), findsOneWidget);
    await cubit.close();
  });

  testWidgets(
    'history remains accessible when the latest report has no photos',
    (tester) async {
      final cubit = _HistoryCubit(_HistoryApi({'assessments': []}));
      await tester.pumpWidget(
        BlocProvider<HairTestCubit>.value(
          value: cubit,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ScalpPhotosGalleryCard(state: HairTestState()),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('More photos'));
      await tester.pumpAndSettle();
      expect(find.text('No assessment photos found.'), findsOneWidget);
      await cubit.close();
    },
  );
}
