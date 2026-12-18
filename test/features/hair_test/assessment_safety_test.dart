import 'dart:async';
import 'dart:io';

import 'package:dr_hair/core/storage/app_local_cache.dart';
import 'package:dio/dio.dart';
import 'package:dr_hair/features/hair_test/presentation/viewmodels/hair_test_cubit.dart';
import 'package:dr_hair/features/hair_test/domain/models/hair_photo_analysis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/features/treatment/data/patient_clinical_api.dart';

class _SyntheticClinicalApi extends PatientClinicalApi {
  Map<String, dynamic> record = {
    'assessments': [],
    'reports': [],
    'care_plans': [],
  };
  @override
  Future<Map<String, dynamic>> getClinicalRecord(String token) async => record;
}

class _DelayedClinicalApi extends PatientClinicalApi {
  bool delayFirstPatient = false;
  final response = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> getClinicalRecord(String token) async {
    if (token == 'patient-a-token' && delayFirstPatient) return response.future;
    return {'assessments': [], 'reports': [], 'care_plans': []};
  }
}

class _GatedCache extends Fake implements AppLocalCache {
  final inner = AppLocalCache.inMemory();
  final writeStarted = Completer<void>();
  final allowWrite = Completer<void>();
  bool gateRecoveryWrite = false;
  @override
  String? getString(String key) => inner.getString(key);
  @override
  bool? getBool(String key) => inner.getBool(key);
  @override
  Future<void> remove(String key) => inner.remove(key);
  @override
  Future<void> put(String key, Object value) async {
    if (gateRecoveryWrite && key == 'hair_test_submission_result_patient-a') {
      gateRecoveryWrite = false;
      writeStarted.complete();
      await allowWrite.future;
    }
    await inner.put(key, value);
  }
}

void main() {
  test('account switch waits for an in-flight recovery write before clearing old data', () async {
    final cache = _GatedCache();
    final api = _SyntheticClinicalApi();
    final cubit = HairTestCubit(cache: cache, clinicalApi: api);
    await cubit.bindPatient('patient-a', sessionToken: 'patient-a-token');
    cubit.emit(
      cubit.state.copyWith(
        submissionConflictReference: 'SENT-A',
        primaryConcern: 'Patient A draft',
      ),
    );
    api.record = {
      'assessments': [
        {
          'reference_no': 'SENT-A',
          'full_name': 'Patient A',
          'status': 'submitted',
        },
      ],
      'reports': [],
      'care_plans': [],
    };
    cache.gateRecoveryWrite = true;
    final recovery = cubit.openConflictingSubmission();
    await cache.writeStarted.future;
    api.record = {'assessments': [], 'reports': [], 'care_plans': []};
    final switchAccount = cubit.bindPatient(
      'patient-b',
      sessionToken: 'patient-b-token',
    );
    cache.allowWrite.complete();
    await Future.wait([recovery, switchAccount]);
    expect(cache.getString('hair_test_submission_result_patient-a'), isNull);
    expect(cache.getString('hair_test_submission_result_patient-b'), isNull);
    expect(cubit.state.patientId, 'patient-b');
    expect(cubit.state.name, isNot('Patient A'));
    await cubit.close();
  });

  test('a delayed recovery cannot put the previous patient report into a new session', () async {
    final cache = AppLocalCache.inMemory();
    final api = _DelayedClinicalApi();
    final cubit = HairTestCubit(cache: cache, clinicalApi: api);
    await cubit.bindPatient('patient-a', sessionToken: 'patient-a-token');
    cubit.emit(
      cubit.state.copyWith(
        submissionConflictReference: 'SENT-A',
        primaryConcern: 'Patient A draft',
      ),
    );
    api.delayFirstPatient = true;
    final recovery = cubit.openConflictingSubmission();
    await cubit.bindPatient('patient-b', sessionToken: 'patient-b-token');
    api.response.complete({
      'assessments': [
        {
          'reference_no': 'SENT-A',
          'full_name': 'Patient A',
          'status': 'submitted',
        },
      ],
      'reports': [],
      'care_plans': [],
    });
    await recovery;
    expect(cubit.state.patientId, 'patient-b');
    expect(cubit.state.referenceNo, isNull);
    expect(cubit.state.name, isNot('Patient A'));
    expect(cache.getString('hair_test_submission_result_patient-b'), isNull);
    await cubit.close();
  });

  test('a changed retry opens the sent report and preserves edits as a new retest after restart', () async {
    final cache = AppLocalCache.inMemory();
    final directory = await Directory.systemTemp.createTemp(
      'drhair-conflict-test-',
    );
    final photo = File('${directory.path}/synthetic.jpg');
    await photo.writeAsBytes([0xff, 0xd8, 0xff, 0xd9]);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final api = _SyntheticClinicalApi();
    final keys = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path.contains('submit_form')) {
            final data = options.data as FormData;
            keys.add(
              data.fields
                  .firstWhere((field) => field.key == 'submission_key')
                  .value,
            );
            if (keys.length == 1) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 409,
                    data: {
                      'error': {
                        'code': 'CONFLICT',
                        'details': {
                          'reference_no': 'SENT-1',
                          'reason': 'ASSESSMENT_ALREADY_SUBMITTED',
                        },
                      },
                    },
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
            } else {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'data': {
                      'reference_no': 'NEW-2',
                      'ai_assessment_status': 'ready',
                      'ai_assessment': {'ai_status': 'available'},
                    },
                  },
                ),
              );
            }
          } else {
            handler.reject(DioException(requestOptions: options));
          }
        },
      ),
    );
    var cubit = HairTestCubit(cache: cache, dio: dio, clinicalApi: api);
    await cubit.bindPatient(
      'synthetic-patient',
      sessionToken: 'synthetic-token',
    );
    cubit
      ..selectGender('Male')
      ..selectPrimaryConcern('Not sure')
      ..selectDuration('Less than 6 months')
      ..selectMainConcern('Crown thinning')
      ..selectRecentEvents('None')
      ..selectDandruff('Not sure')
      ..selectStressLevel('Moderate')
      ..selectGutHealth('Not sure')
      ..selectHairFallTrend('Not sure')
      ..selectScalpSymptoms('Not sure')
      ..setAllergyStatus('Not sure')
      ..setCurrentMedicationsStatus('Not sure');
    cubit.emit(
      cubit.state.copyWith(
        photos: {'Front Hairline': photo.path},
        optimizedPhotos: {'Front Hairline': photo.path},
        photoAnalysis: {
          'Front Hairline': HairPhotoAnalysis(
            label: 'Front Hairline',
            photoPath: photo.path,
            status: HairDetectionStatus.hairDetected,
            confidence: 0.95,
            message: 'Verified and stored.',
            details: '',
            assetUrl: '/api/v1/media/assets/synthetic-front',
          ),
        },
      ),
    );
    await cubit.submitTest(
      sessionToken: 'synthetic-token',
      patientName: 'Synthetic',
    );
    expect(cubit.state.submissionConflictReference, 'SENT-1');
    expect(cubit.state.isSubmitted, isFalse);
    await cubit.syncFromHomeSummary(status: 'submitted', referenceNo: 'SENT-1');
    expect(cubit.state.isSubmitted, isFalse);
    expect(cubit.state.primaryConcern, 'Not sure');
    await cubit.close();

    api.record = {
      'assessments': [
        {
          'reference_no': 'SENT-1',
          'full_name': 'Synthetic',
          'main_concern': 'Earlier answer',
          'status': 'submitted',
        },
      ],
      'reports': [],
      'care_plans': [],
    };
    cubit = HairTestCubit(cache: cache, dio: dio, clinicalApi: api);
    await cubit.bindPatient(
      'synthetic-patient',
      sessionToken: 'synthetic-token',
    );
    expect(cubit.state.submissionConflictReference, 'SENT-1');
    expect(cubit.state.primaryConcern, 'Not sure');
    expect(cubit.state.photos['Front Hairline'], photo.path);
    await cubit.openConflictingSubmission();
    expect(cubit.state.referenceNo, 'SENT-1');
    expect(cubit.state.primaryConcern, 'Earlier answer');
    expect(cubit.state.isSubmitted, isTrue);
    await cubit.close();

    cubit = HairTestCubit(cache: cache, dio: dio, clinicalApi: api);
    await cubit.bindPatient(
      'synthetic-patient',
      sessionToken: 'synthetic-token',
    );
    expect(cubit.state.isSubmitted, isTrue);
    expect(cubit.state.isRetesting, isTrue);
    expect(cubit.state.primaryConcern, 'Earlier answer');
    cubit.startRetest();
    expect(cubit.state.primaryConcern, 'Not sure');
    expect(cubit.state.photos['Front Hairline'], photo.path);
    expect(cubit.state.submissionKey, isNull);
    await cubit.submitTest(
      sessionToken: 'synthetic-token',
      patientName: 'Synthetic',
    );
    expect(cubit.state.referenceNo, 'NEW-2');
    expect(keys, hasLength(2));
    expect(keys.last, isNot(keys.first));
    await cubit.close();
  });

  test('a response without a reference keeps the draft instead of reporting success', () async {
    final cache = AppLocalCache.inMemory();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {'status': 'success'},
            ),
          );
        },
      ),
    );
    final cubit = HairTestCubit(cache: cache, dio: dio);
    cubit
      ..selectGender('Male')
      ..selectPrimaryConcern('Not sure')
      ..selectDuration('Less than 6 months')
      ..selectMainConcern('Crown thinning')
      ..selectRecentEvents('None')
      ..selectDandruff('Not sure')
      ..selectStressLevel('Moderate')
      ..selectGutHealth('Not sure')
      ..selectHairFallTrend('Not sure')
      ..selectScalpSymptoms('Not sure')
      ..setAllergyStatus('Not sure')
      ..setCurrentMedicationsStatus('Not sure');
    await cubit.submitTest(sessionToken: 'synthetic', patientName: 'Synthetic');
    expect(cubit.state.isSubmitted, isFalse);
    expect(cubit.state.isCompleted, isFalse);
    expect(cubit.state.submissionKey, isNotEmpty);
    expect(cache.getString('hair_test_draft_v2'), contains('Not sure'));
    expect(cache.getBool('has_completed_hair_test'), isNot(true));
    await cubit.close();
  });

  test(
    'session suspension hides the draft until the same patient returns',
    () async {
      final cache = AppLocalCache.inMemory();
      final cubit = HairTestCubit(cache: cache);
      await cubit.bindPatient('synthetic-a');
      cubit.selectPrimaryConcern('Not sure');
      await cubit.suspendForReauthentication();
      expect(cubit.state.primaryConcern, isNull);
      await cubit.bindPatient('synthetic-b');
      expect(cubit.state.primaryConcern, isNull);
      await cubit.bindPatient('synthetic-a');
      expect(cubit.state.primaryConcern, 'Not sure');
      await cubit.close();
    },
  );

  test(
    'an expired session leaves the submitted draft available locally',
    () async {
      final cache = AppLocalCache.inMemory();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 401),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );
      final cubit = HairTestCubit(cache: cache, dio: dio);
      cubit
        ..selectGender('Male')
        ..selectPrimaryConcern('Not sure')
        ..selectDuration('Less than 6 months')
        ..selectMainConcern('Crown thinning')
        ..selectRecentEvents('None')
        ..selectDandruff('Not sure')
        ..selectStressLevel('Moderate')
        ..selectGutHealth('Not sure')
        ..selectHairFallTrend('Not sure')
        ..selectScalpSymptoms('Not sure')
        ..setAllergyStatus('Not sure')
        ..setCurrentMedicationsStatus('Not sure');
      await cubit.submitTest(sessionToken: 'expired', patientName: 'Synthetic');
      expect(cubit.state.isSubmitted, isFalse);
      expect(cubit.state.errorMessage, contains('session has expired'));
      expect(cache.getString('hair_test_draft_v2'), contains('Not sure'));
      await cubit.close();
    },
  );

  test(
    'deleted-account responses do not retain a draft as a session expiry',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 401,
                  data: {'code': 'ACCOUNT_DELETED'},
                ),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );
      final cubit = HairTestCubit(cache: AppLocalCache.inMemory(), dio: dio);
      await cubit.bindPatient('synthetic', sessionToken: 'expired');
      var expiryCallbacks = 0;
      cubit.onSessionExpired = () async {
        expiryCallbacks++;
      };
      cubit
        ..selectGender('Male')
        ..selectPrimaryConcern('Not sure')
        ..selectDuration('Less than 6 months')
        ..selectMainConcern('Crown thinning')
        ..selectRecentEvents('None')
        ..selectDandruff('Not sure')
        ..selectStressLevel('Moderate')
        ..selectGutHealth('Not sure')
        ..selectHairFallTrend('Not sure')
        ..selectScalpSymptoms('Not sure')
        ..setAllergyStatus('Not sure')
        ..setCurrentMedicationsStatus('Not sure');
      await cubit.submitTest(sessionToken: 'expired', patientName: 'Synthetic');
      expect(expiryCallbacks, 0);
      await cubit.close();
    },
  );

  test(
    'retry after a network failure keeps the same persisted submission key',
    () async {
      final cache = AppLocalCache.inMemory();
      final seen = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final data = options.data as FormData;
            seen.add(
              data.fields
                  .firstWhere((field) => field.key == 'submission_key')
                  .value,
            );
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );
      final first = HairTestCubit(cache: cache, dio: dio);
      first.selectGender('Male');
      first.selectPrimaryConcern('Not sure');
      first.selectDuration('Less than 6 months');
      first.selectMainConcern('Crown thinning');
      first.selectRecentEvents('None');
      first.selectDandruff('Not sure');
      first.selectStressLevel('Moderate');
      first.selectGutHealth('Not sure');
      first.selectHairFallTrend('Not sure');
      first.selectScalpSymptoms('Not sure');
      first.setAllergyStatus('Not sure');
      first.setCurrentMedicationsStatus('Not sure');
      await first.submitTest(
        sessionToken: 'synthetic',
        patientName: 'Test patient',
      );
      expect(first.state.isSubmitted, isFalse);
      await first.close();
      final restored = HairTestCubit(cache: cache, dio: dio);
      await restored.loadSavedState();
      await restored.submitTest(
        sessionToken: 'synthetic',
        patientName: 'Test patient',
      );
      expect(seen, hasLength(2));
      expect(seen.first, matches(RegExp(r'^[a-f0-9]{64}$')));
      expect(seen.last, seen.first);
      await restored.close();
    },
  );

  test(
    'missing session keeps the draft and never reports submission',
    () async {
      final cache = AppLocalCache.inMemory();
      final cubit = HairTestCubit(cache: cache);
      cubit.selectPrimaryConcern('Not sure');
      await cubit.submitTest();
      expect(cubit.state.isCompleted, isFalse);
      expect(cubit.state.isSubmitted, isFalse);
      expect(cubit.state.errorMessage, contains('sign in'));
      expect(cache.getString('hair_test_draft_v2'), isNotNull);
      await cubit.close();
    },
  );

  test(
    'missing saved answers are not replaced by invented health values',
    () async {
      final cache = AppLocalCache.inMemory({'has_completed_hair_test': true});
      final cubit = HairTestCubit(cache: cache);
      await cubit.loadSavedState();
      expect(cubit.state.stage, isNull);
      expect(cubit.state.dandruff, isNull);
      await cubit.close();
    },
  );
}
