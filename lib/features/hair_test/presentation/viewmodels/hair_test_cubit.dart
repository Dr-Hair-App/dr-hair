import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/media/data/smart_image_upload_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/app_local_cache.dart';
import '../../../../core/storage/secure_session_store.dart';
import '../../../../core/utils/sdui_overlay_event_bus.dart';
import '../../../treatment/data/patient_clinical_api.dart';
import '../../data/hair_image_detector.dart';
import '../../domain/models/hair_photo_analysis.dart';
import '../../domain/models/ai_assessment_model.dart';
import 'hair_test_state.dart';
import 'assessment_gender_config.dart';

const _unavailableAiAssessment = AiAssessmentModel(
  isAvailable: false,
  scalpHealthScore: 0,
  stageClassification: '',
  summary: 'Your assessment was received, but the AI summary is temporarily unavailable. Please retry or contact the clinic.',
  nextStepType: 'unavailable',
);

class _AsyncSemaphore {
  _AsyncSemaphore(this.limit);

  final int limit;
  int _active = 0;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();

  Future<T> withPermit<T>(Future<T> Function() task) async {
    if (_active >= limit) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    } else {
      _active++;
    }

    try {
      return await task();
    } finally {
      if (_waiters.isEmpty) {
        _active--;
      } else {
        _waiters.removeFirst().complete();
      }
    }
  }
}

class HairTestCubit extends Cubit<HairTestState> {
  static const int maxConcurrentPhotoUploads = 3;

  final ImagePicker _imagePicker;
  final AppLocalCache _cache;
  final SmartImageUploadService _imageUploadService;
  final Dio? _dio;
  final PatientClinicalApi _clinicalApi;
  Future<void> Function()? onSessionExpired;
  String? _patientId;
  String? _sessionToken;
  final Set<String> _aiStatusPollingReferences = <String>{};
  final Map<String, int> _photoCheckGeneration = {};
  final _AsyncSemaphore _photoProcessingSlots = _AsyncSemaphore(
    maxConcurrentPhotoUploads,
  );
  HairTestState? _retestDraft;
  HairTestState? _reportBeforeRetest;
  Future<void>? _pendingRecoveryCacheWrites;

  String get _draftKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_draft_${_patientId}_v2'
      : 'hair_test_draft_v2';
  String get _legacyDraftKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_draft_${_patientId}_v1'
      : 'hair_test_draft_v1';
  String get _completedKey => _patientId != null && _patientId!.isNotEmpty
      ? 'has_completed_hair_test_$_patientId'
      : 'has_completed_hair_test';
  String get _stageKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_stage_$_patientId'
      : 'hair_test_stage';
  String get _dandruffKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_dandruff_$_patientId'
      : 'hair_test_dandruff';
  String get _nameKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_name_$_patientId'
      : 'hair_test_name';
  String get _ageKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_age_$_patientId'
      : 'hair_test_age';
  String get _aiAssessmentKey => _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_ai_assessment_$_patientId'
      : 'hair_test_ai_assessment';
  String get _submissionResultKey =>
      _patientId != null && _patientId!.isNotEmpty
      ? 'hair_test_submission_result_$_patientId'
      : 'hair_test_submission_result';

  PatientClinicalApi get clinicalApi => _clinicalApi;
  String? get sessionToken => _sessionToken;

  /// Retains this patient's draft for reauthentication while removing all
  /// patient information from the visible and in-memory assessment state.
  Future<void> suspendForReauthentication() async {
    if (_patientId != null && !state.isSubmitted) {
      await _cache.put(_draftKey, jsonEncode(_draftJson()));
    }
    _patientId = null;
    _sessionToken = null;
    _retestDraft = null;
    _reportBeforeRetest = null;
    _photoCheckGeneration.clear();
    if (!isClosed) emit(const HairTestState());
  }

  HairTestCubit({
    ImagePicker? imagePicker,
    AppLocalCache? cache,
    SmartImageUploadService? imageUploadService,
    Dio? dio,
    PatientClinicalApi? clinicalApi,
  }) : _imagePicker = imagePicker ?? ImagePicker(),
       _cache = cache ?? AppLocalCache.instance,
       _imageUploadService =
           imageUploadService ?? const SmartImageUploadService(),
       // ignore: prefer_initializing_formals
       _dio = dio,
       _clinicalApi =
           clinicalApi ??
           PatientClinicalApi(
             client: dio != null
                 ? DioClient(
                     baseUrl: ApiEndpoints.backendBaseUrl,
                     customDio: dio,
                   )
                 : null,
           ),
       super(const HairTestState());

  Future<void> bindPatient(String? patientId, {String? sessionToken}) async {
    final previousPatientId = _patientId;
    final identityChanged = previousPatientId != patientId;
    if (identityChanged &&
        (previousPatientId != null ||
            (patientId != null && patientId.isNotEmpty))) {
      final previousState = state;
      final previousDraft = _retestDraft;
      final previousReport = _reportBeforeRetest;
      _retestDraft = null;
      _reportBeforeRetest = null;
      // Clear visible patient data before any asynchronous cleanup or load for
      // the next identity, so a new account can never briefly see the old draft.
      emit(const HairTestState());
      _patientId = null;
      _sessionToken = null;
      final pendingRecovery = _pendingRecoveryCacheWrites;
      if (pendingRecovery != null) {
        try {
          await pendingRecovery;
        } catch (_) {}
      }
      await _clearPatientScopedData(
        previousPatientId,
        previousState,
        additionalStates: [?previousDraft, ?previousReport],
      );
      if (isClosed) return;
    }
    if (patientId == null || patientId.isEmpty) {
      _patientId = null;
      _sessionToken = null;
      if (!isClosed) emit(const HairTestState());
      return;
    }
    _patientId = patientId;
    _sessionToken = sessionToken;
    await loadSavedState();
    if (!isClosed && state.patientId != patientId) {
      emit(state.copyWith(patientId: patientId));
    }
    if (sessionToken != null && sessionToken.isNotEmpty) {
      final hasLocalData =
          state.aiAssessment != null ||
          (state.isCompleted &&
              state.referenceNo != null &&
              state.referenceNo!.isNotEmpty);
      if (state.isRetesting || !hasLocalData) {
        await _syncWithBackend(sessionToken);
      }
    }
  }

  Future<void> _clearPatientScopedData(
    String? patientId,
    HairTestState previousState, {
    List<HairTestState> additionalStates = const [],
  }) async {
    final photoDeletes = <Future<void>>[];
    final deletedPaths = <String>{};
    for (final snapshot in [previousState, ...additionalStates]) {
      for (final entry in snapshot.photos.entries) {
        final path = entry.value;
        if (path.startsWith('http://') ||
            path.startsWith('https://') ||
            !deletedPaths.add(path)) {
          continue;
        }
        photoDeletes.add(
          _imageUploadService.deletePrepared(
            path,
            snapshot.optimizedPhotos[entry.key],
          ),
        );
      }
    }
    await Future.wait(photoDeletes);
    final scopedKeys = patientId == null || patientId.isEmpty
        ? const <String>[]
        : [
            'hair_test_draft_${patientId}_v2',
            'hair_test_draft_${patientId}_v1',
            'hair_test_language_$patientId',
            'has_completed_hair_test_$patientId',
            'hair_test_stage_$patientId',
            'hair_test_dandruff_$patientId',
            'hair_test_name_$patientId',
            'hair_test_age_$patientId',
            'hair_test_ai_assessment_$patientId',
            'hair_test_submission_result_$patientId',
          ];
    for (final key in [
      ...scopedKeys,
      'hair_test_draft_v2',
      'hair_test_draft_v1',
      'hair_test_language',
      'has_completed_hair_test',
      'has_skipped_hair_test',
      'hair_test_stage',
      'hair_test_dandruff',
      'hair_test_name',
      'hair_test_age',
      'hair_test_ai_assessment',
      'hair_test_submission_result',
    ]) {
      await _cache.remove(key);
    }
  }

  Future<void>? _inFlightSyncFuture;
  DateTime? _lastSyncAt;
  DateTime? _lastAiStatusCheckAt;

  Future<void> _syncWithBackend(String token) async {
    final inFlight = _inFlightSyncFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _performSyncWithBackend(token);
    _inFlightSyncFuture = future;
    try {
      await future;
      _lastSyncAt = DateTime.now();
    } finally {
      if (identical(_inFlightSyncFuture, future)) {
        _inFlightSyncFuture = null;
      }
    }
  }

  Future<void> _performSyncWithBackend(String token) async {
    try {
      if (state.submissionConflictReference != null && !state.isSubmitted) {
        return;
      }
      final record = await _clinicalApi.getClinicalRecord(token);
      if (isClosed || _sessionToken != token) return;
      if ((state.isRetesting || state.submissionConflictReference != null) &&
          !state.isSubmitted) {
        return;
      }
      final rawReports = record['reports'] as List? ?? [];
      final reports = rawReports
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      final assessments = record['assessments'] as List? ?? [];
      final submitted = assessments
          .whereType<Map>()
          .where((a) => a['status'] != 'draft')
          .toList();
      final rawCarePlans = record['care_plans'] as List? ?? [];
      final carePlans = rawCarePlans
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      final Map<String, dynamic>? activeCarePlan = carePlans.isNotEmpty
          ? carePlans.first
          : null;

      if (submitted.isNotEmpty || reports.isNotEmpty || carePlans.isNotEmpty) {
        final latest = submitted.isNotEmpty ? submitted.first : null;
        final refNo = latest?['reference_no']?.toString();
        final stage = latest?['hair_loss_stage']?.toString();
        final serverStatus =
            latest?['status']?.toString() ??
            (carePlans.isNotEmpty ? 'reviewed' : 'submitted');

        AiAssessmentModel? aiModel = refNo == state.referenceNo
            ? state.aiAssessment
            : null;
        final rawAi = latest?['ai_assessment'];
        if (rawAi is Map) {
          try {
            aiModel = AiAssessmentModel.fromJson(
              Map<String, dynamic>.from(rawAi),
            );
            await _cache.put(_aiAssessmentKey, jsonEncode(aiModel.toJson()));
          } catch (_) {}
        }

        final aiStatus =
            latest?['ai_assessment_status']?.toString() ??
            (aiModel != null ? 'ready' : 'idle');
        final aiPending = aiStatus == 'queued' || aiStatus == 'processing';
        final photoRecords = latest?['scalp_photos'] is List
            ? List<dynamic>.from(latest!['scalp_photos'] as List)
            : const <dynamic>[];
        final serverPhotos = _photosFromScalpPhotoRecords(
          photoRecords,
          refNo == state.referenceNo ? state.photos : const {},
        );
        final photoAnalysis = _photoVerificationForAssessment(
          aiModel,
          markMissingUnavailable: !aiPending,
          sourcePhotos: serverPhotos,
          previousAnalysis: refNo == state.referenceNo
              ? state.photoAnalysis
              : const {},
          photoRecords: photoRecords,
        );

        if (!isClosed &&
            _sessionToken == token &&
            !((state.isRetesting ||
                    state.submissionConflictReference != null) &&
                !state.isSubmitted)) {
          emit(
            state.copyWith(
              isCompleted: submitted.isNotEmpty ? true : state.isCompleted,
              referenceNo: refNo,
              stage: stage,
              name: latest?['full_name']?.toString() ?? state.name,
              age: latest?['age']?.toString() ?? state.age,
              dandruff: latest?['dandruff']?.toString() ?? state.dandruff,
              clinicalReports: reports,
              assessmentStatus: serverStatus,
              aiAssessmentStatus: aiStatus,
              isSubmitting: false,
              isSubmitted: state.isRetesting
                  ? state.isSubmitted
                  : submitted.isNotEmpty,
              doctorCarePlan: activeCarePlan,
              aiAssessment: aiModel,
              clearAiAssessment: aiModel == null,
              photos: serverPhotos,
              photoAnalysis: photoAnalysis,
            ),
          );
          if (state.isRetesting && state.isSubmitted) {
            _reportBeforeRetest = state;
          }
        }
        if (aiPending && refNo != null && refNo.isNotEmpty) {
          unawaited(_pollAiAssessmentStatus(refNo, token));
        }
        if (submitted.isNotEmpty) {
          await _cache.put(_completedKey, true);
        }
        if (stage != null) await _cache.put(_stageKey, stage);
        return;
      }
    } catch (_) {}

    // In-progress answers/photos are intentionally local Hive drafts. The
    // backend is called once, with the final multipart submission.
  }

  Future<bool> loadAssessmentByReference(
    String referenceNo, {
    bool allowDraftReplacement = false,
  }) async {
    final cleanRef = referenceNo.trim();
    if (cleanRef.isEmpty) return false;

    if (!allowDraftReplacement &&
        state.referenceNo == cleanRef &&
        !(state.isRetesting && !state.isSubmitted) &&
        (state.isCompleted || state.aiAssessment != null)) {
      return true;
    }

    final token = _sessionToken;
    if (token != null && token.isNotEmpty) {
      try {
        final record = await _clinicalApi.getClinicalRecord(token);
        if (isClosed ||
            _sessionToken != token ||
            (!allowDraftReplacement &&
                state.isRetesting &&
                !state.isSubmitted)) {
          return false;
        }
        final rawReports = record['reports'] as List? ?? [];
        final reports = rawReports
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        final assessments = record['assessments'] as List? ?? [];
        final matching = assessments
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .firstWhere(
              (a) => a['reference_no']?.toString() == cleanRef,
              orElse: () => <String, dynamic>{},
            );

        if (matching.isNotEmpty) {
          final rawAi = matching['ai_assessment'];
          AiAssessmentModel? aiModel;
          if (rawAi is Map) {
            try {
              aiModel = AiAssessmentModel.fromJson(
                Map<String, dynamic>.from(rawAi),
              );
            } catch (_) {}
          }
          final aiStatus =
              matching['ai_assessment_status']?.toString() ??
              (aiModel != null ? 'ready' : 'idle');
          final aiPending = aiStatus == 'queued' || aiStatus == 'processing';
          final photoRecords = matching['scalp_photos'] is List
              ? List<dynamic>.from(matching['scalp_photos'] as List)
              : const <dynamic>[];
          final serverPhotos = _photosFromScalpPhotoRecords(
            photoRecords,
            cleanRef == state.referenceNo && !allowDraftReplacement
                ? state.photos
                : const {},
          );
          final photoAnalysis = _photoVerificationForAssessment(
            aiModel,
            markMissingUnavailable: !aiPending,
            sourcePhotos: serverPhotos,
            previousAnalysis:
                cleanRef == state.referenceNo && !allowDraftReplacement
                ? state.photoAnalysis
                : const {},
            photoRecords: photoRecords,
          );

          if (!isClosed &&
              _sessionToken == token &&
              (allowDraftReplacement ||
                  !(state.isRetesting && !state.isSubmitted))) {
            emit(
              HairTestState(
                patientId: state.patientId,
                isCompleted: true,
                isSubmitted: true,
                referenceNo: cleanRef,
                stage: matching['hair_loss_stage']?.toString(),
                primaryConcern:
                    matching['hair_loss_stage']?.toString() ??
                    matching['main_concern']?.toString(),
                mainConcern: matching['main_concern']?.toString(),
                recentEvents:
                    matching['recent_events'] is List &&
                        (matching['recent_events'] as List).isNotEmpty
                    ? (matching['recent_events'] as List).first.toString()
                    : null,
                duration: matching['duration']?.toString(),
                selectedGender: matching['gender']?.toString(),
                name: matching['full_name']?.toString() ?? '',
                age: matching['age']?.toString() ?? '',
                dandruff: matching['dandruff']?.toString(),
                stressLevel: matching['stress_level']?.toString(),
                gutHealth: matching['gut_health']?.toString(),
                familyHistory: matching['family_history']?.toString(),
                hairFallTrend: matching['hair_fall_increasing']?.toString(),
                scalpSymptoms:
                    (matching['scalp_symptoms'] is List &&
                        (matching['scalp_symptoms'] as List).isNotEmpty)
                    ? (matching['scalp_symptoms'] as List).first.toString()
                    : null,
                allergyStatus: matching['allergy_status']?.toString(),
                allergyDetails: matching['allergy_details']?.toString() ?? '',
                currentMedicationsStatus: matching['current_medications_status']
                    ?.toString(),
                currentMedications:
                    matching['current_medications']?.toString() ?? '',
                clinicalReports: reports,
                assessmentStatus: matching['status']?.toString() ?? 'submitted',
                aiAssessmentStatus: aiStatus,
                isSubmitting: false,
                aiAssessment: aiModel,
                photos: serverPhotos,
                photoAnalysis: photoAnalysis,
              ),
            );
          }
          if (aiPending) {
            unawaited(_pollAiAssessmentStatus(cleanRef, token));
          }
          return !isClosed && state.referenceNo == cleanRef;
        }
      } catch (_) {}
    }

    return false;
  }

  /// Opens the already-sent assessment while keeping edited answers as a new
  /// unfinished retest. A new retry key is created only after the patient has
  /// explicitly chosen to open the confirmed earlier submission.
  Future<void> openConflictingSubmission() async {
    if (isClosed) return;
    final reference = state.submissionConflictReference?.trim() ?? '';
    if (reference.isEmpty || state.isSubmitting) return;
    final patient = _patientId;
    final token = _sessionToken;
    final resultKey = _submissionResultKey;
    final completedKey = _completedKey;
    final nameKey = _nameKey;
    final ageKey = _ageKey;
    final stageKey = _stageKey;
    final dandruffKey = _dandruffKey;
    final aiKey = _aiAssessmentKey;
    final draftKey = _draftKey;
    bool sameSession() =>
        !isClosed && _patientId == patient && _sessionToken == token;
    Future<void> write(Future<void> Function() operation) async {
      if (!sameSession()) throw StateError('Assessment session changed.');
      await operation();
      if (!sameSession()) throw StateError('Assessment session changed.');
    }

    final priorDraft = state;
    emit(state.copyWith(isSubmitting: true, clearErrorMessage: true));
    final loaded = await loadAssessmentByReference(
      reference,
      allowDraftReplacement: true,
    );
    if (!sameSession()) return;
    if (!loaded) {
      emit(
        priorDraft.copyWith(
          isSubmitting: false,
          errorMessage: 'Could not load the sent assessment. Your edited draft is still saved.',
        ),
      );
      return;
    }
    final report = state;
    final draft = priorDraft.copyWith(
      isSubmitting: false,
      isSubmitted: false,
      isCompleted: true,
      isRetesting: true,
      referenceNo: reference,
      clearSubmissionKey: true,
      clearSubmissionConflictReference: true,
      clearErrorMessage: true,
    );
    const angles = {
      'Front Hairline': 'front',
      'Crown / Top': 'top',
      'Left Side / Temple': 'left',
      'Right Side / Temple': 'right',
      'Back Scalp': 'back',
    };
    Future<void> saveRecovery() async {
      await write(
        () => _cache.put(
          resultKey,
          jsonEncode({
            'reference_no': reference,
            'assessment_status': report.assessmentStatus,
            'ai_assessment_status': report.aiAssessmentStatus,
            'ai_assessment': report.aiAssessment?.toJson(),
            'test': {
              'full_name': report.name,
              'age': report.age,
              'gender': report.selectedGender,
              'hair_loss_stage': report.stage,
              'main_concern': report.primaryConcern,
              'duration': report.duration,
              'dandruff': report.dandruff,
              'gut_health': report.gutHealth,
              'stress_level': report.stressLevel,
              'family_history': report.familyHistory,
              'hair_fall_increasing': report.hairFallTrend,
              'scalp_symptoms': [
                if (report.scalpSymptoms != null) report.scalpSymptoms,
              ],
              'allergy_status': report.allergyStatus,
              'allergy_details': report.allergyDetails,
              'current_medications_status': report.currentMedicationsStatus,
              'current_medications': report.currentMedications,
              'scalp_photos': [
                for (final photo in report.photos.entries)
                  if (angles[photo.key] != null)
                    {'angle': angles[photo.key], 'url': photo.value},
              ],
            },
          }),
        ),
      );
      await write(() => _cache.put(completedKey, true));
      await write(() => _cache.put(nameKey, report.name));
      await write(() => _cache.put(ageKey, report.age));
      if (report.stage == null) {
        await write(() => _cache.remove(stageKey));
      } else {
        await write(() => _cache.put(stageKey, report.stage!));
      }
      if (report.dandruff == null) {
        await write(() => _cache.remove(dandruffKey));
      } else {
        await write(() => _cache.put(dandruffKey, report.dandruff!));
      }
      if (report.aiAssessment == null) {
        await write(() => _cache.remove(aiKey));
      } else {
        await write(
          () => _cache.put(aiKey, jsonEncode(report.aiAssessment!.toJson())),
        );
      }
      await write(() => _cache.put(draftKey, jsonEncode(_draftJson(draft))));
    }

    final pendingRecovery = saveRecovery();
    _pendingRecoveryCacheWrites = pendingRecovery;
    try {
      await pendingRecovery;
    } catch (_) {
      if (sameSession()) {
        emit(
          priorDraft.copyWith(
            isSubmitting: false,
            errorMessage:
                'Could not save your edited draft safely. Please try again.',
          ),
        );
      }
      return;
    } finally {
      if (identical(_pendingRecoveryCacheWrites, pendingRecovery)) {
        _pendingRecoveryCacheWrites = null;
      }
    }
    if (!sameSession()) return;
    _retestDraft = draft;
    _reportBeforeRetest = report;
    emit(report.copyWith(isRetesting: true, isSubmitted: true));
  }

  /// Synchronizes assessment state in real time from the home summary API
  /// without requiring a full heavy assessment-result fetch.
  Future<void> syncFromHomeSummary({
    required String status,
    String? referenceNo,
    String? stage,
    String? doctorReviewNote,
    Map<String, dynamic>? doctorCarePlan,
  }) async {
    if (isClosed) return;
    if ((state.isRetesting || state.submissionConflictReference != null) &&
        !state.isSubmitted) {
      return;
    }
    final cleanStatus = status.trim().toLowerCase();
    if (cleanStatus.isEmpty || cleanStatus == 'none') return;

    final isReviewed = cleanStatus == 'reviewed';
    final isUnderReview = cleanStatus == 'under_review';
    final completed =
        isReviewed ||
        isUnderReview ||
        cleanStatus == 'submitted' ||
        state.isCompleted;

    final updated = state.copyWith(
      assessmentStatus: cleanStatus,
      isCompleted: completed,
      isSubmitted: completed || state.isSubmitted,
      referenceNo: (referenceNo != null && referenceNo.isNotEmpty)
          ? referenceNo
          : state.referenceNo,
      stage: (stage != null && stage.isNotEmpty) ? stage : state.stage,
      doctorReviewNote:
          (doctorReviewNote != null && doctorReviewNote.isNotEmpty)
          ? doctorReviewNote
          : state.doctorReviewNote,
      doctorCarePlan: doctorCarePlan ?? state.doctorCarePlan,
    );
    emit(updated);

    try {
      final rawSubmission = _cache.getString(_submissionResultKey);
      if (rawSubmission != null && rawSubmission.isNotEmpty) {
        final decoded = jsonDecode(rawSubmission);
        if (decoded is Map<String, dynamic>) {
          decoded['assessment_status'] = cleanStatus;
          if (referenceNo != null && referenceNo.isNotEmpty) {
            decoded['reference_no'] = referenceNo;
          }
          await _cache.put(_submissionResultKey, jsonEncode(decoded));
        }
      }
    } catch (_) {}
  }

  Future<void> loadSavedState() async {
    try {
      await _cache.remove(_legacyDraftKey);
      final useLegacyCache = _patientId == null;
      final hasCompleted =
          _cache.getBool(_completedKey) ??
          (useLegacyCache ? _cache.getBool('has_completed_hair_test') : null) ??
          false;
      var restored = state;
      final rawDraft =
          _cache.getString(_draftKey) ??
          (useLegacyCache ? _cache.getString('hair_test_draft_v2') : null);
      if (rawDraft != null) {
        try {
          final draft = jsonDecode(rawDraft) as Map<String, dynamic>;
          restored = restored.copyWith(
            currentStep: ((draft['currentStep'] as num?)?.toInt() ?? 0)
                .clamp(0, state.totalSteps - 1)
                .toInt(),
            submissionKey: draft['submissionKey'] as String?,
            submissionConflictReference:
                draft['submissionConflictReference'] as String?,
            isRetesting: draft['isRetesting'] as bool? ?? false,
            name: draft['name'] as String?,
            age: draft['age'] as String?,
            selectedGender: assessmentGender(
              draft['selectedGender'] as String?,
            ),
            stage: draft['stage'] as String?,
            primaryConcern: draft['primaryConcern'] as String?,
            mainConcern: draft['mainConcern'] as String?,
            recentEvents: draft['recentEvents'] as String?,
            duration: draft['duration'] as String?,
            dandruff: draft['dandruff'] as String?,
            gutHealth: draft['gutHealth'] as String?,
            stressLevel: draft['stressLevel'] as String?,
            familyHistory: draft['familyHistory'] as String?,
            hairFallTrend: draft['hairFallTrend'] as String?,
            scalpSymptoms: draft['scalpSymptoms'] as String?,
            allergyStatus: draft['allergyStatus'] as String?,
            allergyDetails: draft['allergyDetails'] as String? ?? '',
            currentMedicationsStatus:
                draft['currentMedicationsStatus'] as String?,
            currentMedications: draft['currentMedications'] as String? ?? '',
            medicalConditions: draft['medicalConditions'] as String? ?? '',
            photos:
                (draft['photos'] as Map?)?.map(
                  (key, value) => MapEntry(key.toString(), value.toString()),
                ) ??
                const {},
            optimizedPhotos:
                (draft['optimizedPhotos'] as Map?)?.map(
                  (key, value) => MapEntry(key.toString(), value.toString()),
                ) ??
                const {},
            photoAnalysis:
                (draft['photoAnalysis'] as Map?)?.map(
                  (key, value) => MapEntry(
                    key.toString(),
                    HairPhotoAnalysis.fromJson(
                      Map<String, dynamic>.from(value as Map),
                    ),
                  ),
                ) ??
                const {},
          );
        } catch (_) {
          await _cache.remove(_draftKey);
        }
      }
      // Migrate in-progress per-photo checks from older app versions. New
      // drafts defer image review to the combined assessment submission.
      final recoveredAnalysis = Map<String, HairPhotoAnalysis>.from(
        restored.photoAnalysis,
      );
      for (final entry in recoveredAnalysis.entries.toList()) {
        if (entry.value.isAnalyzing) {
          recoveredAnalysis[entry.key] = HairPhotoAnalysis(
            label: entry.value.label,
            photoPath: entry.value.photoPath,
            status: HairDetectionStatus.awaitingAssessment,
            confidence: 0,
            message: 'Your photo will be reviewed with the assessment.',
            details: 'Image review is combined with assessment submission.',
          );
        }
      }
      restored = restored.copyWith(photoAnalysis: recoveredAnalysis);
      final savedStage =
          _cache.getString(_stageKey) ??
          (useLegacyCache ? _cache.getString('hair_test_stage') : null);
      final savedDandruff =
          _cache.getString(_dandruffKey) ??
          (useLegacyCache ? _cache.getString('hair_test_dandruff') : null);
      final savedName =
          _cache.getString(_nameKey) ??
          (useLegacyCache ? _cache.getString('hair_test_name') : null) ??
          '';
      final savedAge =
          _cache.getString(_ageKey) ??
          (useLegacyCache ? _cache.getString('hair_test_age') : null) ??
          '';

      AiAssessmentModel? savedAiModel;
      final rawAiString =
          _cache.getString(_aiAssessmentKey) ??
          (useLegacyCache ? _cache.getString('hair_test_ai_assessment') : null);
      if (rawAiString != null && rawAiString.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawAiString);
          if (decoded is Map) {
            savedAiModel = AiAssessmentModel.fromJson(
              Map<String, dynamic>.from(decoded),
            );
          }
        } catch (_) {}
      }

      Map<String, dynamic>? savedSubmission;
      final rawSubmission =
          _cache.getString(_submissionResultKey) ??
          (useLegacyCache
              ? _cache.getString('hair_test_submission_result')
              : null);
      if (rawSubmission != null && rawSubmission.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawSubmission);
          if (decoded is Map) {
            savedSubmission = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }

      if (savedSubmission != null) {
        final rawCachedAi = savedSubmission['ai_assessment'];
        if (rawCachedAi is Map) {
          try {
            savedAiModel = AiAssessmentModel.fromJson(
              Map<String, dynamic>.from(rawCachedAi),
            );
          } catch (_) {}
        }
        final cachedTest = savedSubmission['test'] is Map
            ? Map<String, dynamic>.from(savedSubmission['test'] as Map)
            : const <String, dynamic>{};
        final photoRecords = cachedTest['scalp_photos'] is List
            ? List<dynamic>.from(cachedTest['scalp_photos'] as List)
            : const <dynamic>[];
        final localPhotos = await _existingLocalPhotoPaths(
          savedSubmission['local_photo_paths'],
        );
        final localOptimizedPhotos = await _existingLocalPhotoPaths(
          savedSubmission['local_optimized_photo_paths'],
        );
        final restoredPhotos = _photosFromScalpPhotoRecords(photoRecords, {
          if (!restored.isRetesting) ...restored.photos,
          ...localPhotos,
        });
        final reportBase = restored.isRetesting
            ? HairTestState(patientId: restored.patientId, isRetesting: true)
            : restored;
        final reportState = reportBase.copyWith(
          isCompleted: true,
          isSubmitted: true,
          referenceNo: savedSubmission['reference_no']?.toString(),
          assessmentStatus:
              savedSubmission['assessment_status']?.toString() ?? 'submitted',
          aiAssessmentStatus:
              savedSubmission['ai_assessment_status']?.toString() ??
              (savedAiModel == null ? 'queued' : 'ready'),
          name: savedName.isNotEmpty
              ? savedName
              : (cachedTest['full_name']?.toString() ?? ''),
          age: savedAge.isNotEmpty
              ? savedAge
              : (cachedTest['age']?.toString() ?? ''),
          selectedGender: assessmentGender(cachedTest['gender']?.toString()),
          stage: savedStage ?? cachedTest['hair_loss_stage']?.toString(),
          primaryConcern:
              cachedTest['hair_loss_stage']?.toString() ??
              cachedTest['main_concern']?.toString(),
          mainConcern: cachedTest['main_concern']?.toString(),
          recentEvents:
              cachedTest['recent_events'] is List &&
                  (cachedTest['recent_events'] as List).isNotEmpty
              ? (cachedTest['recent_events'] as List).first.toString()
              : null,
          duration: cachedTest['duration']?.toString(),
          dandruff: savedDandruff ?? cachedTest['dandruff']?.toString(),
          gutHealth: cachedTest['gut_health']?.toString(),
          stressLevel: cachedTest['stress_level']?.toString(),
          familyHistory: cachedTest['family_history']?.toString(),
          hairFallTrend: cachedTest['hair_fall_increasing']?.toString(),
          scalpSymptoms:
              cachedTest['scalp_symptoms'] is List &&
                  (cachedTest['scalp_symptoms'] as List).isNotEmpty
              ? (cachedTest['scalp_symptoms'] as List).first.toString()
              : null,
          allergyStatus: cachedTest['allergy_status']?.toString(),
          allergyDetails: cachedTest['allergy_details']?.toString(),
          currentMedicationsStatus: cachedTest['current_medications_status']
              ?.toString(),
          currentMedications: cachedTest['current_medications']?.toString(),
          aiAssessment: savedAiModel,
          photos: restoredPhotos,
          optimizedPhotos: {
            if (!restored.isRetesting) ...restored.optimizedPhotos,
            ...localOptimizedPhotos,
          },
          photoAnalysis: _photoVerificationForAssessment(
            savedAiModel,
            markMissingUnavailable:
                savedSubmission['ai_assessment_status'] == 'ready' ||
                savedSubmission['ai_assessment_status'] == 'failed',
            sourcePhotos: restoredPhotos,
            previousAnalysis: restored.isRetesting
                ? const {}
                : restored.photoAnalysis,
            photoRecords: photoRecords,
          ),
        );
        if (restored.isRetesting) {
          _retestDraft = restored.copyWith(
            isCompleted: true,
            isSubmitted: false,
            referenceNo: savedSubmission['reference_no']?.toString(),
          );
          _reportBeforeRetest = reportState;
        }
        emit(reportState);
      } else if (hasCompleted) {
        final hasObservedPattern = restored.primaryConcern != null;
        final reportBase = restored.isRetesting
            ? HairTestState(patientId: restored.patientId, isRetesting: true)
            : restored;
        final reportState = reportBase.copyWith(
          isCompleted: true,
          isSubmitted: restored.isRetesting,
          name: savedName,
          age: savedAge,
          stage: hasObservedPattern ? null : savedStage,
          clearStage: hasObservedPattern,
          dandruff: savedDandruff,
          aiAssessment: savedAiModel,
        );
        if (restored.isRetesting) {
          _retestDraft = restored.copyWith(isCompleted: true);
          _reportBeforeRetest = reportState;
        }
        emit(reportState);
      } else if (rawDraft != null) {
        emit(restored.copyWith(aiAssessment: savedAiModel));
      }
    } catch (_) {}
  }

  Future<void> nextStep({
    String? sessionToken,
    String? patientName,
    int? patientAge,
    String? patientGender,
  }) async {
    final validationMessage = _validationMessageForCurrentStep();
    if (validationMessage != null) {
      emit(state.copyWith(errorMessage: validationMessage));
      return;
    }

    if (state.currentStep < state.totalSteps - 1) {
      emit(
        state.copyWith(
          currentStep: state.currentStep + 1,
          clearErrorMessage: true,
        ),
      );
      _saveDraft();
    } else {
      await submitTest(
        sessionToken: sessionToken,
        patientName: patientName,
        patientAge: patientAge,
        patientGender: patientGender,
      );
    }
  }

  String? _validationMessageForCurrentStep() {
    return _validationMessageForState(state, state.currentStep);
  }

  Future<void> skipPhotosAndSubmit({
    String? sessionToken,
    String? patientName,
    int? patientAge,
    String? patientGender,
  }) async {
    emit(state.copyWith(currentStep: state.totalSteps - 1));
    await submitTest(
      sessionToken: sessionToken,
      patientName: patientName,
      patientAge: patientAge,
      patientGender: patientGender,
    );
  }

  void editStep(int step) {
    if (step < 0 || step >= state.totalSteps || isClosed) return;
    emit(state.copyWith(currentStep: step, clearErrorMessage: true));
    _saveDraft();
  }

  void prevStep() {
    if (state.currentStep > 0) {
      emit(
        state.copyWith(
          currentStep: state.currentStep - 1,
          clearErrorMessage: true,
        ),
      );
      _saveDraft();
    }
  }

  Future<void> submitTest({
    String? sessionToken,
    String? patientName,
    int? patientAge,
    String? patientGender,
  }) async {
    if (state.isSubmitting) return;
    final submittingPatientId = _patientId;
    sessionToken = sessionToken?.trim().isNotEmpty == true
        ? sessionToken!.trim()
        : _sessionToken?.trim();
    if (sessionToken == null || sessionToken.isEmpty) {
      _saveDraft();
      emit(
        state.copyWith(
          errorMessage: 'Please sign in to submit your assessment. Your answers are saved on this device.',
        ),
      );
      return;
    }
    for (var step = 0; step < state.totalSteps - 1; step++) {
      final message = _validationMessageForStep(step);
      if (message != null) {
        emit(state.copyWith(currentStep: step, errorMessage: message));
        return;
      }
    }
    final name = patientName?.trim().isNotEmpty == true
        ? patientName!.trim()
        : state.name.trim();
    final age = patientAge?.toString() ?? state.age.trim();
    final gender = state.selectedGender ?? assessmentGender(patientGender);
    final stage = state.stage;
    final duration = state.duration;
    final dandruff = state.dandruff;
    final gutHealth = state.gutHealth;
    final stressLevel = state.stressLevel;
    final familyHistory = state.familyHistory;

    {
      if (name.isEmpty) {
        emit(
          state.copyWith(
            errorMessage: 'Complete your profile before sending the assessment to the clinic.',
          ),
        );
        return;
      }
      final random = Random.secure();
      final submissionKey =
          state.submissionKey ??
          List<int>.generate(
            32,
            (_) => random.nextInt(256),
          ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
      emit(
        state.copyWith(
          submissionKey: submissionKey,
          isSubmitting: true,
          uploadProgress: 0,
          clearErrorMessage: true,
        ),
      );
      // Persist before the network request, so a restart retries the same operation.
      try {
        await _cache.put(_draftKey, jsonEncode(_draftJson()));
      } catch (_) {
        emit(
          state.copyWith(
            isSubmitting: false,
            clearUploadProgress: true,
            errorMessage:
                'Could not save your assessment safely. Please try again.',
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          isSubmitting: true,
          uploadProgress: 0,
          clearErrorMessage: true,
          name: name,
          age: age,
        ),
      );

      try {
        const photoFieldPrefix = {
          'Front Hairline': 'photo_front',
          'Crown / Top': 'photo_top',
          'Left Side / Temple': 'photo_left',
          'Right Side / Temple': 'photo_right',
          'Back Scalp': 'photo_back',
        };
        final formFields = <String, dynamic>{
          'full_name': name,
          'submission_key': submissionKey,
          'background_ai': 'true',
          'photo_selection_order': jsonEncode(
            state.photos.keys
                .map((key) => photoFieldPrefix[key])
                .whereType<String>()
                .toList(),
          ),
          if (age.isNotEmpty) 'age': age,
          if (gender?.isNotEmpty == true) 'gender': gender,
          'duration': ?duration,
          if (state.primaryConcern?.isNotEmpty == true)
            'primary_concern': state.primaryConcern,
          if (stage?.isNotEmpty == true) 'stage': stage,
          if (state.primaryConcern?.isNotEmpty == true)
            'hair_loss_stage': state.primaryConcern,
          if (state.primaryConcern?.isNotEmpty == true)
            'hair_fall_pattern': state.primaryConcern,
          if (state.mainConcern != null) 'main_concern': state.mainConcern,
          if (state.recentEvents != null)
            'recent_events': jsonEncode([state.recentEvents]),
          'dandruff': ?dandruff,
          'gut_health': ?gutHealth,
          'stress_level': ?stressLevel,
          'family_history': ?familyHistory,
          if (state.hairFallTrend?.isNotEmpty == true)
            'hair_fall_increasing': state.hairFallTrend,
          if (state.scalpSymptoms?.isNotEmpty == true)
            'scalp_symptoms': jsonEncode([state.scalpSymptoms]),
          if (state.allergyStatus?.isNotEmpty == true)
            'allergy_status': state.allergyStatus,
          if (state.allergyStatus == 'Yes, I have allergies' &&
              state.allergyDetails.trim().isNotEmpty)
            'allergy_details': state.allergyDetails.trim(),
          if (state.currentMedicationsStatus?.isNotEmpty == true)
            'current_medications_status': state.currentMedicationsStatus,
          if (state.currentMedicationsStatus == 'Yes' &&
              state.currentMedications.trim().isNotEmpty)
            'current_medications': state.currentMedications.trim(),
          if (state.medicalConditions.trim().isNotEmpty)
            'medical_conditions': jsonEncode(
              state.medicalConditions
                  .split(RegExp(r'[,\n]'))
                  .map((value) => value.trim())
                  .where((value) => value.isNotEmpty)
                  .toList(),
            ),
        };
        for (final entry in photoFieldPrefix.entries) {
          final legacyPath = switch (entry.key) {
            'Left Side / Temple' =>
              state.photos['Side Profile / Temples'] ??
                  state.photos['Side Profile'],
            'Back Scalp' => state.photos['Back / Vertex'],
            _ => null,
          };
          final originalPath = state.photos[entry.key] ?? legacyPath;
          if (originalPath == null || originalPath.isEmpty) continue;
          if (originalPath.startsWith('http://') ||
              originalPath.startsWith('https://')) {
            formFields['${entry.value}_url'] = originalPath;
            continue;
          }

          final analysis = state.photoAnalysis[entry.key];
          final mediaUrl = analysis?.assetUrl;
          if (analysis?.status != HairDetectionStatus.hairDetected ||
              mediaUrl == null ||
              mediaUrl.isEmpty) {
            throw FileSystemException(
              'Wait for ${entry.key} photo verification and secure upload, then retry.',
            );
          }
          formFields['${entry.value}_url'] = mediaUrl;
        }
        final client = _dio != null
            ? null
            : DioClient(baseUrl: ApiEndpoints.backendBaseUrl);
        final dioToUse = _dio ?? client!.dio;
        final uploadTrace = developer.TimelineTask()
          ..start('assessment.submit');
        late final Response<Map<String, dynamic>> response;
        try {
          response = await dioToUse.post<Map<String, dynamic>>(
            ApiEndpoints.hairTestSubmitForm,
            data: FormData.fromMap(formFields),
            options: Options(
              contentType: Headers.multipartFormDataContentType,
              headers: {'Authorization': 'Bearer $sessionToken'},
              connectTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 120),
              receiveTimeout: const Duration(seconds: 120),
            ),
            onSendProgress: (sent, total) {
              if (total <= 0 || isClosed || _patientId != submittingPatientId) {
                return;
              }
              final progress = (sent / total).clamp(0.0, 1.0).toDouble();
              final prev = state.uploadProgress ?? 0.0;
              if (progress < 1.0 && (progress - prev).abs() < 0.05) {
                return;
              }
              emit(state.copyWith(uploadProgress: progress));
            },
          );
        } finally {
          uploadTrace.finish();
        }
        if (isClosed || _patientId != submittingPatientId) return;
        final referenceNo =
            response.data?['reference_no']?.toString() ??
            response.data?['data']?['reference_no']?.toString() ??
            response.data?['data']?['test']?['reference_no']?.toString();
        if (referenceNo == null || referenceNo.trim().isEmpty) {
          throw const FormatException(
            'Assessment submission was not confirmed.',
          );
        }
        final responseData = response.data?['data'];
        final cachedSubmission = responseData is Map
            ? Map<String, dynamic>.from(responseData)
            : Map<String, dynamic>.from(response.data ?? const {});
        cachedSubmission['local_photo_paths'] = _localPhotoPaths(state.photos);
        cachedSubmission['local_optimized_photo_paths'] = _localPhotoPaths(
          state.optimizedPhotos,
        );
        await _cache.put(_submissionResultKey, jsonEncode(cachedSubmission));

        final rawAi =
            response.data?['data']?['ai_assessment'] ??
            response.data?['data']?['test']?['ai_assessment'];
        AiAssessmentModel? aiModel;
        if (rawAi is Map) {
          try {
            aiModel = AiAssessmentModel.fromJson(
              Map<String, dynamic>.from(rawAi),
            );
            await _cache.put(_aiAssessmentKey, jsonEncode(aiModel.toJson()));
          } catch (_) {}
        }
        final aiStatus =
            response.data?['data']?['ai_assessment_status']?.toString() ??
            (aiModel != null ? 'ready' : 'queued');
        final aiPending = aiStatus == 'queued' || aiStatus == 'processing';
        final photoAnalysis = _photoVerificationForAssessment(
          aiModel,
          markMissingUnavailable: !aiPending,
        );

        emit(
          state.copyWith(
            referenceNo: referenceNo,
            assessmentStatus: 'submitted',
            aiAssessmentStatus: aiStatus,
            isSubmitting: false,
            clearUploadProgress: true,
            isSubmitted: true,
            isCompleted: true,
            isRetesting: false,
            clearErrorMessage: true,
            aiAssessment: aiModel,
            clearSubmissionConflictReference: true,
            clearAiAssessment: aiModel == null,
            photoAnalysis: photoAnalysis,
          ),
        );
        SduiOverlayEventBus.emit('assessment.completed');

        if (aiPending) {
          unawaited(_pollAiAssessmentStatus(referenceNo, sessionToken));
        }
      } on DioException catch (dioErr) {
        if (isClosed || _patientId != submittingPatientId) return;
        final responseData = dioErr.response?.data;
        final error = responseData is Map && responseData['error'] is Map
            ? responseData['error'] as Map
            : const {};
        final details = error['details'] is Map
            ? error['details'] as Map
            : responseData is Map && responseData['details'] is Map
            ? responseData['details'] as Map
            : const {};
        final conflictReference =
            dioErr.response?.statusCode == 409 &&
                (error['code'] == 'ASSESSMENT_ALREADY_SUBMITTED' ||
                    (error['code'] == 'CONFLICT' &&
                        details['reason'] == 'ASSESSMENT_ALREADY_SUBMITTED'))
            ? details['reference_no']?.toString().trim()
            : null;
        final accountDeleted =
            responseData is Map &&
            (responseData['code'] == 'ACCOUNT_DELETED' ||
                (responseData['message']?.toString().toLowerCase().contains(
                      'deleted by clinic administration',
                    ) ??
                    false));
        final serverMessage = dioErr.response?.data is Map
            ? (dioErr.response?.data['message'] ??
                      dioErr.response?.data['error']?['message'])
                  ?.toString()
            : null;
        emit(
          state.copyWith(
            isSubmitting: false,
            clearUploadProgress: true,
            submissionConflictReference: conflictReference?.isNotEmpty == true
                ? conflictReference
                : null,
            errorMessage: conflictReference?.isNotEmpty == true
                ? 'An earlier assessment was sent. Your edited answers and photos were not sent. Open the report to keep them as a new draft.'
                : dioErr.response?.statusCode == 401 && !accountDeleted
                ? 'Your session has expired. Your answers and photos are saved on this device.'
                : serverMessage ?? 'Assessment could not be sent to the clinic. Check your connection and try again.',
          ),
        );
        if (conflictReference?.isNotEmpty == true) {
          try {
            await _cache.put(_draftKey, jsonEncode(_draftJson()));
          } catch (_) {}
        }
        if (dioErr.response?.statusCode == 401 &&
            !accountDeleted &&
            _sessionToken == sessionToken &&
            onSessionExpired != null) {
          await onSessionExpired!();
        }
        return;
      } on FileSystemException catch (error) {
        emit(
          state.copyWith(
            isSubmitting: false,
            clearUploadProgress: true,
            errorMessage: error.message.isNotEmpty ? error.message : 'Assessment photos could not be prepared. Try selecting them again.',
          ),
        );
        return;
      } catch (_) {
        emit(
          state.copyWith(
            isSubmitting: false,
            clearUploadProgress: true,
            errorMessage: 'Assessment could not be sent to the clinic. Check your connection and try again.',
          ),
        );
        return;
      }
    }

    _retestDraft = null;
    _reportBeforeRetest = null;
    try {
      await _cache.put(_completedKey, true);
      await _cache.put('has_completed_hair_test', true);
      await _cache.put('has_skipped_hair_test', false);
      if (state.stage != null) {
        await _cache.put(_stageKey, state.stage!);
        await _cache.put('hair_test_stage', state.stage!);
      } else {
        await _cache.remove(_stageKey);
        await _cache.remove('hair_test_stage');
      }
      if (state.dandruff != null) {
        await _cache.put(_dandruffKey, state.dandruff!);
        await _cache.put('hair_test_dandruff', state.dandruff!);
      }
      await _cache.put(_nameKey, state.name);
      await _cache.put(_ageKey, state.age);
      await _cache.remove(_draftKey);
    } catch (_) {}
  }

  String? _validationMessageForStep(int step) {
    final answerState = state.copyWith(currentStep: step);
    // Keep the same validation rules for forward navigation and submission.
    return _validationMessageForState(answerState, step);
  }

  String? _validationMessageForState(HairTestState value, int step) {
    switch (step) {
      case 0:
        if (assessmentGender(value.selectedGender) == null) {
          return 'Choose your gender to continue.';
        }
        return value.primaryConcern == null && value.stage == null
            ? 'Choose an illustration, or select “Not sure.”'
            : null;
      case 1:
        if (value.duration == null) {
          return 'Choose how long you have noticed hair loss to continue.';
        }
        if (value.mainConcern == null) {
          return 'Choose where thinning is most noticeable.';
        }
        if (value.recentEvents == null) {
          return 'Choose a recent change, or select “Prefer not to say.”';
        }
        return null;
      case 2:
        return value.dandruff == null
            ? 'Choose a scalp condition to continue.'
            : null;
      case 3:
        return value.stressLevel == null
            ? 'Choose a stress level to continue.'
            : null;
      case 4:
        return value.gutHealth == null
            ? 'Choose a digestion and gut-health option to continue.'
            : null;
      case 5:
        return null;
      case 6:
        return value.hairFallTrend == null
            ? 'Choose whether the hair loss is changing quickly to continue.'
            : null;
      case 7:
        return value.scalpSymptoms == null
            ? 'Choose whether scalp symptoms are present to continue.'
            : null;
      case 8:
        if (value.allergyStatus == null) {
          return 'Choose an allergy option to continue.';
        }
        if (value.allergyStatus == 'Yes, I have allergies' &&
            value.allergyDetails.trim().isEmpty) {
          return 'List the known allergies, or choose “Not sure.”';
        }
        if (value.currentMedicationsStatus == null) {
          return 'Choose a medicines and supplements option to continue.';
        }
        if (value.currentMedicationsStatus == 'Yes' &&
            value.currentMedications.trim().isEmpty) {
          return 'List current medicines or supplements, or choose “Not sure.”';
        }
        return null;
      case 9:
        if (!value.hasAllRequiredPhotos) {
          return 'Please add all 5 scalp views to submit.';
        }
        return null;
      default:
        return null;
    }
  }

  void startRetest() {
    if (_retestDraft != null) {
      emit(
        _retestDraft!.copyWith(
          isSubmitted: false,
          isRetesting: true,
          referenceNo: state.referenceNo,
          patientId: _patientId,
        ),
      );
    } else {
      _reportBeforeRetest = state;
      emit(
        HairTestState(
          isRetesting: true,
          isCompleted: state.isCompleted,
          referenceNo: state.referenceNo,
          patientId: state.patientId,
        ),
      );
    }
    _saveDraft();
    for (final entry in state.photoAnalysis.entries.toList()) {
      if (entry.value.isAnalyzing ||
          entry.value.status == HairDetectionStatus.awaitingAssessment) {
        unawaited(retryPhotoAnalysis(entry.key));
      }
    }
  }

  void cancelRetest() {
    if (state.isCompleted && _reportBeforeRetest != null) {
      _retestDraft = state;
      _saveDraft();
      emit(
        (_reportBeforeRetest ?? state).copyWith(
          isRetesting: true,
          isSubmitted: true,
        ),
      );
    }
  }

  Future<void> markAssessmentSkipped() async {
    _saveDraft();
    await _cache.put('has_skipped_hair_test', true);
  }

  void dismissReport() {
    emit(
      state.copyWith(
        isSubmitted: false,
        isRetesting: false,
        currentStep: 0,
        clearErrorMessage: true,
      ),
    );
  }

  Future<Uri?> getReportDownloadUri(String reportId) async {
    final token = _sessionToken;
    if (token == null || token.isEmpty) return null;
    try {
      return await _clinicalApi.getReportDownloadUri(
        accessToken: token,
        reportId: reportId,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshClinicalReports({bool force = false}) async {
    final token = _sessionToken;
    if (token == null || token.isEmpty) return;
    final lastSync = _lastSyncAt;
    if (!force &&
        lastSync != null &&
        DateTime.now().difference(lastSync) < const Duration(seconds: 10)) {
      return;
    }
    await _syncWithBackend(token);
  }

  void setPatientInfo({String? name, String? age}) {
    emit(
      state.copyWith(
        name: name ?? state.name,
        age: age ?? state.age,
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void selectGender(String gender) {
    final normalized = assessmentGender(gender);
    if (normalized == null ||
        normalized == assessmentGender(state.selectedGender)) {
      return;
    }
    emit(
      state.copyWith(
        selectedGender: normalized,
        clearStage: true,
        clearGenderAnswers: true,
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void prefillGender(String? gender) {
    final normalized = assessmentGender(gender);
    if (state.selectedGender == null &&
        normalized != null &&
        !state.isCompleted &&
        !state.isSubmitted) {
      emit(state.copyWith(selectedGender: normalized));
    }
  }

  void selectMainConcern(String value) {
    emit(state.copyWith(mainConcern: value, clearErrorMessage: true));
    _saveDraft();
  }

  void selectRecentEvents(String value) {
    emit(state.copyWith(recentEvents: value, clearErrorMessage: true));
    _saveDraft();
  }

  void selectStage(String stage) {
    emit(
      state.copyWith(
        stage: stage,
        primaryConcern: stage,
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void selectPrimaryConcern(String concern) {
    emit(
      state.copyWith(
        primaryConcern: concern,
        clearStage: true,
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void selectDandruff(String condition) {
    emit(state.copyWith(dandruff: condition, clearErrorMessage: true));
    _saveDraft();
  }

  void selectGutHealth(String gut) {
    emit(state.copyWith(gutHealth: gut, clearErrorMessage: true));
    _saveDraft();
  }

  void selectStressLevel(String level) {
    emit(state.copyWith(stressLevel: level, clearErrorMessage: true));
    _saveDraft();
  }

  void selectFamilyHistory(String history) {
    emit(state.copyWith(familyHistory: history, clearErrorMessage: true));
    _saveDraft();
  }

  void selectHairFallTrend(String trend) {
    emit(state.copyWith(hairFallTrend: trend, clearErrorMessage: true));
    _saveDraft();
  }

  void selectScalpSymptoms(String symptoms) {
    emit(state.copyWith(scalpSymptoms: symptoms, clearErrorMessage: true));
    _saveDraft();
  }

  void setAllergyStatus(String status) {
    emit(
      state.copyWith(
        allergyStatus: status,
        allergyDetails: status == 'Yes, I have allergies'
            ? state.allergyDetails
            : '',
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void setAllergyDetails(String details) {
    emit(state.copyWith(allergyDetails: details, clearErrorMessage: true));
    _saveDraft();
  }

  void setCurrentMedicationsStatus(String status) {
    emit(
      state.copyWith(
        currentMedicationsStatus: status,
        currentMedications: status == 'Yes' ? state.currentMedications : '',
        clearErrorMessage: true,
      ),
    );
    _saveDraft();
  }

  void setCurrentMedications(String medications) {
    emit(
      state.copyWith(currentMedications: medications, clearErrorMessage: true),
    );
    _saveDraft();
  }

  void setMedicalConditions(String conditions) {
    emit(
      state.copyWith(medicalConditions: conditions, clearErrorMessage: true),
    );
    _saveDraft();
  }

  void selectDuration(String duration) {
    emit(state.copyWith(duration: duration, clearErrorMessage: true));
    _saveDraft();
  }

  Map<String, HairPhotoUploadStatus> _photoUploadsWith(
    String label,
    HairPhotoUploadStatus? status,
  ) {
    final updated = Map<String, HairPhotoUploadStatus>.from(state.photoUploads);
    if (status == null) {
      updated.remove(label);
    } else {
      updated[label] = status;
    }
    return updated;
  }

  void _setPhotoUploadStatus(String label, HairPhotoUploadStatus status) {
    emit(state.copyWith(photoUploads: _photoUploadsWith(label, status)));
  }

  Future<void> pickPhoto({
    required String label,
    required ImageSource source,
  }) async {
    if (state.isPickingImage) {
      emit(
        state.copyWith(
          errorMessage: 'Please finish choosing the current photo first.',
        ),
      );
      return;
    }
    if (state.photoUploads.containsKey(label) ||
        state.photoAnalysis[label]?.isAnalyzing == true) {
      emit(
        state.copyWith(
          errorMessage: 'This scalp photo is already being checked.',
        ),
      );
      return;
    }

    final previousPhotoPath = state.photos[label];
    final previousOptimizedPath = state.optimizedPhotos[label];
    final previousAnalysis = state.photoAnalysis[label];
    final previousAssetUrl = previousAnalysis?.assetUrl;
    emit(
      state.copyWith(
        isPickingImage: true,
        photoUploads: _photoUploadsWith(
          label,
          const HairPhotoUploadStatus(stage: HairPhotoUploadStage.selecting),
        ),
        errorMessage: null,
      ),
    );
    XFile? selectedFile;
    var selectionGeneration = _photoCheckGeneration[label] ?? 0;
    var currentPhotoPath = '';
    try {
      selectedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 100,
      );

      if (selectedFile != null) {
        final pickedFile = selectedFile;
        selectionGeneration = (_photoCheckGeneration[label] ?? 0) + 1;
        _photoCheckGeneration[label] = selectionGeneration;
        currentPhotoPath = pickedFile.path;
        final legacyLabel = switch (label) {
          'Left Side / Temple' => 'Side Profile / Temples',
          'Back Scalp' => 'Back / Vertex',
          _ => null,
        };
        final selectedPhotos = Map<String, String>.from(state.photos)
          ..remove(label)
          ..remove(legacyLabel)
          ..[label] = pickedFile.path;
        final selectedOptimizedPhotos =
            Map<String, String>.from(state.optimizedPhotos)
              ..remove(label)
              ..remove(legacyLabel);
        final selectedAnalysis =
            Map<String, HairPhotoAnalysis>.from(state.photoAnalysis)
              ..remove(legacyLabel)
              ..[label] = HairPhotoAnalysis(
                label: label,
                photoPath: pickedFile.path,
                status: HairDetectionStatus.analyzing,
                confidence: 0,
                message: 'Preparing your photo…',
                details:
                    'Your photo stays on this device while it is prepared.',
              );
        emit(
          state.copyWith(
            photos: selectedPhotos,
            optimizedPhotos: selectedOptimizedPhotos,
            photoAnalysis: selectedAnalysis,
            isPickingImage: false,
            photoUploads: _photoUploadsWith(
              label,
              const HairPhotoUploadStatus(stage: HairPhotoUploadStage.queued),
            ),
            errorMessage: null,
          ),
        );
        await _photoProcessingSlots.withPermit(() async {
          if (isClosed ||
              _photoCheckGeneration[label] != selectionGeneration ||
              state.photos[label] != pickedFile.path) {
            return;
          }
          _setPhotoUploadStatus(
            label,
            const HairPhotoUploadStatus(stage: HairPhotoUploadStage.preparing),
          );
          final preparationTrace = developer.TimelineTask()
            ..start('assessment.photo.prepare');
          late final PreparedUploadImage prepared;
          try {
            prepared = await _imageUploadService.prepare(
              pickedFile.path,
              maxDimension: 2048,
              quality: 92,
              preferNativeWebP: true,
            );
          } finally {
            preparationTrace.finish();
          }
          if (isClosed ||
              _photoCheckGeneration[label] != selectionGeneration ||
              state.photos[label] != pickedFile.path) {
            await _imageUploadService.deletePrepared(
              prepared.originalPath,
              prepared.uploadPath,
            );
            return;
          }
          if (previousAssetUrl != null) {
            unawaited(_deleteRemotePhoto(previousAssetUrl));
          }
          currentPhotoPath = prepared.originalPath;
          final updatedPhotos = Map<String, String>.from(state.photos)
            ..remove(label)
            ..[label] = prepared.originalPath;
          final updatedOptimizedPhotos = Map<String, String>.from(
            state.optimizedPhotos,
          )..[label] = prepared.uploadPath;
          final updatedAnalysis =
              Map<String, HairPhotoAnalysis>.from(state.photoAnalysis)
                ..[label] = HairPhotoAnalysis(
                  label: label,
                  photoPath: prepared.originalPath,
                  status: HairDetectionStatus.analyzing,
                  confidence: 0,
                  message: 'Uploading photo for its scalp check…',
                  details: 'The photo is stored only after AI confirms it shows a scalp.',
                );
          emit(
            state.copyWith(
              photos: updatedPhotos,
              optimizedPhotos: updatedOptimizedPhotos,
              photoAnalysis: updatedAnalysis,
              photoUploads: _photoUploadsWith(
                label,
                const HairPhotoUploadStatus(
                  stage: HairPhotoUploadStage.uploading,
                ),
              ),
            ),
          );
          _saveDraft();
          await _analyzeUploadedPhoto(
            label: label,
            originalPath: prepared.originalPath,
            uploadPath: prepared.uploadPath,
          );
        });
      } else {
        emit(
          state.copyWith(
            isPickingImage: false,
            photoUploads: _photoUploadsWith(label, null),
          ),
        );
      }
    } catch (e) {
      final message = e is FileSystemException && e.message.isNotEmpty
          ? e.message
          : 'Could not prepare that image. Please choose it again.';
      if (selectedFile != null) {
        if (!isClosed &&
            _photoCheckGeneration[label] == selectionGeneration &&
            state.photos[label] == currentPhotoPath) {
          final failedPhotos = Map<String, String>.from(state.photos)
            ..remove(label);
          final failedOptimizedPhotos = Map<String, String>.from(
            state.optimizedPhotos,
          )..remove(label);
          final failedAnalysis = Map<String, HairPhotoAnalysis>.from(
            state.photoAnalysis,
          )..remove(label);
          if (previousPhotoPath != null) {
            failedPhotos[label] = previousPhotoPath;
          }
          if (previousOptimizedPath != null) {
            failedOptimizedPhotos[label] = previousOptimizedPath;
          }
          if (previousAnalysis != null) {
            failedAnalysis[label] = previousAnalysis;
          }
          emit(
            state.copyWith(
              photos: failedPhotos,
              optimizedPhotos: failedOptimizedPhotos,
              photoAnalysis: failedAnalysis,
              isPickingImage: false,
              photoUploads: _photoUploadsWith(label, null),
              errorMessage: message,
            ),
          );
        }
      } else {
        emit(
          state.copyWith(
            isPickingImage: false,
            photoUploads: _photoUploadsWith(label, null),
            errorMessage: message,
          ),
        );
      }
    }
  }

  Future<void> setPhoto(
    String label,
    String path, [
    HairPhotoAnalysis? precomputedAnalysis,
  ]) async {
    if (state.isPickingImage ||
        state.photoUploads.containsKey(label) ||
        state.photoAnalysis[label]?.isAnalyzing == true) {
      emit(
        state.copyWith(
          errorMessage: 'This scalp photo is already being checked.',
        ),
      );
      return;
    }
    if (precomputedAnalysis != null) {
      final updatedPhotos = Map<String, String>.from(state.photos)
        ..remove(label)
        ..[label] = path;
      final updatedOptimizedPhotos = Map<String, String>.from(
        state.optimizedPhotos,
      )..[label] = path;
      final updatedAnalysis = Map<String, HairPhotoAnalysis>.from(
        state.photoAnalysis,
      )..[label] = precomputedAnalysis;
      emit(
        state.copyWith(
          photos: updatedPhotos,
          optimizedPhotos: updatedOptimizedPhotos,
          photoAnalysis: updatedAnalysis,
          clearErrorMessage: true,
        ),
      );
      _saveDraft();
      return;
    }

    final operationGeneration = (_photoCheckGeneration[label] ?? 0) + 1;
    _photoCheckGeneration[label] = operationGeneration;
    final updatedPhotos = Map<String, String>.from(state.photos);
    updatedPhotos
      ..remove(label)
      ..[label] = path;
    final updatedOptimizedPhotos = Map<String, String>.from(
      state.optimizedPhotos,
    )..[label] = path;
    final updatedAnalysis =
        Map<String, HairPhotoAnalysis>.from(state.photoAnalysis)
          ..[label] = HairPhotoAnalysis(
            label: label,
            photoPath: path,
            status: HairDetectionStatus.analyzing,
            confidence: 0,
            message: 'Preparing your photo…',
            details: 'Your photo stays on this device while it is prepared.',
          );

    emit(
      state.copyWith(
        photos: updatedPhotos,
        optimizedPhotos: updatedOptimizedPhotos,
        photoAnalysis: updatedAnalysis,
        photoUploads: _photoUploadsWith(
          label,
          const HairPhotoUploadStatus(stage: HairPhotoUploadStage.queued),
        ),
        clearErrorMessage: true,
      ),
    );
    try {
      await _photoProcessingSlots.withPermit(() async {
        if (isClosed ||
            _photoCheckGeneration[label] != operationGeneration ||
            state.photos[label] != path) {
          return;
        }
        var storedPath = path;
        var uploadPath = path;
        final isLocalPath =
            !path.startsWith('http://') &&
            !path.startsWith('https://') &&
            !path.contains('/drhair_uploads/');
        final source = File(path);
        if (isLocalPath && await source.exists()) {
          _setPhotoUploadStatus(
            label,
            const HairPhotoUploadStatus(stage: HairPhotoUploadStage.preparing),
          );
          final prepared = await _imageUploadService.prepare(
            path,
            maxDimension: 2048,
            quality: 92,
            preferNativeWebP: true,
          );
          if (isClosed ||
              _photoCheckGeneration[label] != operationGeneration ||
              state.photos[label] != path) {
            await _imageUploadService.deletePrepared(
              prepared.originalPath,
              prepared.uploadPath,
            );
            return;
          }
          storedPath = prepared.originalPath;
          uploadPath = prepared.uploadPath;
        }
        final readyPhotos = Map<String, String>.from(state.photos)
          ..remove(label)
          ..[label] = storedPath;
        final readyOptimizedPhotos = Map<String, String>.from(
          state.optimizedPhotos,
        )..[label] = uploadPath;
        final readyAnalysis =
            Map<String, HairPhotoAnalysis>.from(state.photoAnalysis)
              ..[label] = HairPhotoAnalysis(
                label: label,
                photoPath: storedPath,
                status: HairDetectionStatus.analyzing,
                confidence: 0,
                message: 'Uploading photo for its scalp check…',
                details: 'The photo is stored only after AI confirms it shows a scalp.',
              );
        emit(
          state.copyWith(
            photos: readyPhotos,
            optimizedPhotos: readyOptimizedPhotos,
            photoAnalysis: readyAnalysis,
            photoUploads: _photoUploadsWith(
              label,
              const HairPhotoUploadStatus(
                stage: HairPhotoUploadStage.uploading,
              ),
            ),
          ),
        );
        _saveDraft();
        await _analyzeUploadedPhoto(
          label: label,
          originalPath: storedPath,
          uploadPath: uploadPath,
        );
      });
    } catch (error) {
      if (isClosed ||
          _photoCheckGeneration[label] != operationGeneration ||
          !state.photoUploads.containsKey(label)) {
        return;
      }
      final message = error is FileSystemException && error.message.isNotEmpty
          ? error.message
          : 'Could not prepare this photo. Please choose it again.';
      final failedAnalysis =
          Map<String, HairPhotoAnalysis>.from(state.photoAnalysis)
            ..[label] = HairPhotoAnalysis(
              label: label,
              photoPath: state.photos[label] ?? path,
              status: HairDetectionStatus.verificationUnavailable,
              confidence: 0,
              message: message,
              details: 'The photo could not be prepared or verified.',
            );
      emit(
        state.copyWith(
          photoAnalysis: failedAnalysis,
          photoUploads: _photoUploadsWith(label, null),
          errorMessage: message,
        ),
      );
    }
  }

  Future<void> _analyzeUploadedPhoto({
    required String label,
    required String originalPath,
    required String uploadPath,
  }) async {
    final checkId = (_photoCheckGeneration[label] ?? 0) + 1;
    _photoCheckGeneration[label] = checkId;
    var token = _sessionToken?.trim();
    if (token == null || token.isEmpty) {
      try {
        token = (await SecureSessionStore().readToken())?.trim();
        if (token != null && token.isNotEmpty) {
          _sessionToken = token;
        }
      } catch (_) {}
    }
    if ((token == null || token.isEmpty) &&
        HairImageDetector.analyzerOverride == null) {
      // The production detector is an authenticated patient service. Keep the
      // photo private until a patient session is available; drafts can still
      // be completed and checked when the user signs in.
      if (!isClosed && state.photos[label] == originalPath) {
        final updated = Map<String, HairPhotoAnalysis>.from(
          state.photoAnalysis,
        );
        updated[label] = HairPhotoAnalysis(
          label: label,
          photoPath: originalPath,
          status: HairDetectionStatus.awaitingAssessment,
          confidence: 0,
          message: 'Sign in to check this photo with AI.',
          details: 'Your photo has not been sent for verification.',
        );
        emit(
          state.copyWith(
            photoAnalysis: updated,
            photoUploads: _photoUploadsWith(label, null),
          ),
        );
        _saveDraft();
      }
      return;
    }
    final verificationTrace = developer.TimelineTask()
      ..start('assessment.photo.verify');
    late final HairPhotoAnalysis result;
    try {
      result = await HairImageDetector.analyze(
        uploadPath,
        label: label,
        originalUploadPath: uploadPath,
        sessionToken: token,
        dioClient: _dio,
        onUploadProgress: (progress) {
          if (isClosed || !state.photoUploads.containsKey(label)) return;
          final normalized = progress.clamp(0.0, 1.0);
          final previous = state.photoUploads[label]?.progress;
          if (previous != null &&
              normalized < 1 &&
              normalized - previous < 0.025) {
            return;
          }
          _setPhotoUploadStatus(
            label,
            HairPhotoUploadStatus(
              stage: normalized >= 1
                  ? HairPhotoUploadStage.checking
                  : HairPhotoUploadStage.uploading,
              progress: normalized,
            ),
          );
        },
      );
    } finally {
      verificationTrace.finish();
    }

    if (isClosed ||
        _photoCheckGeneration[label] != checkId ||
        state.photos[label] != originalPath) {
      return;
    }
    final storedResult =
        result.status == HairDetectionStatus.hairDetected &&
            (result.assetUrl == null || result.assetUrl!.isEmpty)
        ? HairPhotoAnalysis(
            label: label,
            photoPath: originalPath,
            status: HairDetectionStatus.verificationUnavailable,
            confidence: 0,
            message: 'The photo check passed, but secure storage did not finish. Please retry.',
            details: 'No media URL was returned by the upload service.',
          )
        : result;
    final updated = Map<String, HairPhotoAnalysis>.from(state.photoAnalysis);
    updated[label] = HairPhotoAnalysis(
      label: label,
      photoPath: originalPath,
      status: storedResult.status,
      confidence: storedResult.confidence,
      message: storedResult.message,
      details: storedResult.details,
      assetUrl: storedResult.assetUrl,
    );
    emit(
      state.copyWith(
        photoAnalysis: updated,
        photoUploads: _photoUploadsWith(label, null),
      ),
    );
    _saveDraft();
  }

  Future<void> retryPhotoAnalysis(String label) async {
    final originalPath = state.photos[label];
    if (originalPath == null || originalPath.isEmpty || isClosed) return;
    if (state.isPickingImage || state.photoUploads.containsKey(label)) return;
    final uploadPath = state.optimizedPhotos[label] ?? originalPath;
    final current = Map<String, HairPhotoAnalysis>.from(state.photoAnalysis);
    current[label] = HairPhotoAnalysis(
      label: label,
      photoPath: originalPath,
      status: HairDetectionStatus.analyzing,
      confidence: 0,
      message: 'Checking whether this is a clear scalp photo…',
      details: 'This retry checks the selected image with the clinic service.',
    );
    emit(
      state.copyWith(
        photoAnalysis: current,
        photoUploads: _photoUploadsWith(
          label,
          const HairPhotoUploadStatus(stage: HairPhotoUploadStage.queued),
        ),
      ),
    );
    await _photoProcessingSlots.withPermit(() async {
      if (isClosed || state.photos[label] != originalPath) return;
      _setPhotoUploadStatus(
        label,
        const HairPhotoUploadStatus(stage: HairPhotoUploadStage.uploading),
      );
      await _analyzeUploadedPhoto(
        label: label,
        originalPath: originalPath,
        uploadPath: uploadPath,
      );
    });
  }

  void removePhoto(String label) {
    _photoCheckGeneration[label] = (_photoCheckGeneration[label] ?? 0) + 1;
    final legacyLabel = switch (label) {
      'Left Side / Temple' => 'Side Profile / Temples',
      'Back Scalp' => 'Back / Vertex',
      _ => null,
    };
    if (legacyLabel != null) {
      _photoCheckGeneration[legacyLabel] =
          (_photoCheckGeneration[legacyLabel] ?? 0) + 1;
    }
    final assetUrl =
        state.photoAnalysis[label]?.assetUrl ??
        (legacyLabel == null
            ? null
            : state.photoAnalysis[legacyLabel]?.assetUrl);
    if (assetUrl != null) unawaited(_deleteRemotePhoto(assetUrl));
    final updatedPhotos = Map<String, String>.from(state.photos);
    final oldOriginal = updatedPhotos.remove(label);
    final oldLegacyOriginal = legacyLabel == null
        ? null
        : updatedPhotos.remove(legacyLabel);
    final updatedOptimizedPhotos = Map<String, String>.from(
      state.optimizedPhotos,
    );
    final oldOptimized = updatedOptimizedPhotos.remove(label);
    final oldLegacyOptimized = legacyLabel == null
        ? null
        : updatedOptimizedPhotos.remove(legacyLabel);
    final updatedAnalysis = Map<String, HairPhotoAnalysis>.from(
      state.photoAnalysis,
    );
    updatedAnalysis.remove(label);
    if (legacyLabel != null) updatedAnalysis.remove(legacyLabel);
    final updatedUploads = _photoUploadsWith(label, null);
    if (legacyLabel != null) updatedUploads.remove(legacyLabel);
    emit(
      state.copyWith(
        photos: updatedPhotos,
        optimizedPhotos: updatedOptimizedPhotos,
        photoAnalysis: updatedAnalysis,
        photoUploads: updatedUploads,
        isPickingImage: false,
        clearErrorMessage: true,
      ),
    );
    if (oldOriginal != null) {
      unawaited(_imageUploadService.deletePrepared(oldOriginal, oldOptimized));
    }
    if (oldLegacyOriginal != null) {
      unawaited(
        _imageUploadService.deletePrepared(
          oldLegacyOriginal,
          oldLegacyOptimized,
        ),
      );
    }
    _saveDraft();
  }

  Map<String, dynamic> _draftJson([HairTestState? snapshot]) {
    final draft = snapshot ?? state;
    return {
      'currentStep': draft.currentStep,
      'submissionKey': draft.submissionKey,
      'submissionConflictReference': draft.submissionConflictReference,
      'isRetesting': draft.isRetesting,
      'name': draft.name,
      'age': draft.age,
      'selectedGender': draft.selectedGender,
      'stage': draft.stage,
      'primaryConcern': draft.primaryConcern,
      'mainConcern': draft.mainConcern,
      'recentEvents': draft.recentEvents,
      'duration': draft.duration,
      'dandruff': draft.dandruff,
      'gutHealth': draft.gutHealth,
      'stressLevel': draft.stressLevel,
      'familyHistory': draft.familyHistory,
      'hairFallTrend': draft.hairFallTrend,
      'scalpSymptoms': draft.scalpSymptoms,
      'allergyStatus': draft.allergyStatus,
      'allergyDetails': draft.allergyDetails,
      'currentMedicationsStatus': draft.currentMedicationsStatus,
      'currentMedications': draft.currentMedications,
      'medicalConditions': draft.medicalConditions,
      'photos': draft.photos,
      'optimizedPhotos': draft.optimizedPhotos,
      'photoAnalysis': draft.photoAnalysis.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
    };
  }

  void _saveDraft() {
    _cache.put(_draftKey, jsonEncode(_draftJson()));
  }

  void _deleteCachedPhotoFiles(HairTestState snapshot) {
    for (final analysis in snapshot.photoAnalysis.values) {
      final assetUrl = analysis.assetUrl;
      if (assetUrl != null) unawaited(_deleteRemotePhoto(assetUrl));
    }
    for (final entry in snapshot.photos.entries) {
      final original = entry.value;
      if (original.startsWith('http://') || original.startsWith('https://')) {
        continue;
      }
      unawaited(
        _imageUploadService.deletePrepared(
          original,
          snapshot.optimizedPhotos[entry.key],
        ),
      );
    }
  }

  Future<void> _deleteRemotePhoto(String assetUrl) async {
    try {
      final uri = Uri.parse(assetUrl);
      final segments = uri.pathSegments;
      final markerIndex = segments.indexOf('assets');
      if (markerIndex < 0 || markerIndex + 1 >= segments.length) return;
      final publicId = segments.skip(markerIndex + 1).join('/');
      if (publicId.isEmpty) return;
      var token = _sessionToken?.trim();
      if (token == null || token.isEmpty) {
        token = (await SecureSessionStore().readToken())?.trim();
      }
      if (token == null || token.isEmpty) return;
      final dioToUse =
          _dio ??
          DioClient(
            baseUrl: ApiEndpoints.backendBaseUrl,
            enableDebugLogging: false,
          ).dio;
      await dioToUse.delete<void>(
        '/api/v1/media',
        data: {'public_id': publicId, 'resource_type': 'image'},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } catch (_) {
      // Deletion is best effort; the API still rejects cross-owner deletion.
    }
  }

  void reset() {
    _deleteCachedPhotoFiles(state);
    unawaited(_cache.remove(_submissionResultKey));
    unawaited(_cache.remove(_aiAssessmentKey));
    emit(const HairTestState());
    _saveDraft();
  }

  Future<void> fetchAiAssessment({
    bool forceRefresh = false,
    String? sessionToken,
  }) async {
    final ref = state.referenceNo;
    if (ref == null || ref.isEmpty) return;
    final token = sessionToken ?? _sessionToken;
    if (token == null || token.isEmpty) return;

    if (!forceRefresh && state.aiAssessment != null) return;
    final dioToUse =
        _dio ??
        DioClient(
          baseUrl: ApiEndpoints.backendBaseUrl,
          enableDebugLogging: false,
        ).dio;
    if (forceRefresh) {
      await dioToUse.post<Map<String, dynamic>>(
        ApiEndpoints.hairTestAiAssessmentRetry(ref),
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    }
    if (!isClosed) {
      emit(state.copyWith(aiAssessmentStatus: 'queued'));
    }
    await _pollAiAssessmentStatus(ref, token);
  }

  /// Rechecks the existing AI job without asking the backend to retry it.
  /// Used for pull-to-refresh and the pending-result action.
  Future<void> refreshAiAssessmentStatus({bool force = false}) async {
    final ref = state.referenceNo?.trim() ?? '';
    final token = _sessionToken;
    if (ref.isEmpty || token == null || token.isEmpty) return;
    if (state.aiAssessment?.isAvailable == true) return;
    final lastCheck = _lastAiStatusCheckAt;
    if (!force &&
        lastCheck != null &&
        DateTime.now().difference(lastCheck) < const Duration(seconds: 5)) {
      return;
    }
    _lastAiStatusCheckAt = DateTime.now();
    await _pollAiAssessmentStatus(
      ref,
      token,
      maxAttempts: 1,
      firstDelay: Duration.zero,
    );
  }

  Map<String, HairPhotoAnalysis> _photoVerificationForAssessment(
    AiAssessmentModel? aiModel, {
    bool markMissingUnavailable = false,
    Map<String, String>? sourcePhotos,
    Map<String, HairPhotoAnalysis>? previousAnalysis,
    List<dynamic> photoRecords = const [],
  }) {
    const labelsByAngle = {
      'front': 'Front Hairline',
      'top': 'Crown / Top',
      'left': 'Left Side / Temple',
      'right': 'Right Side / Temple',
      'temples': 'Left Side / Temple',
      'back': 'Back Scalp',
    };
    final photos = sourcePhotos ?? state.photos;
    final results = <String, HairPhotoAnalysis>{
      ...(previousAnalysis ?? state.photoAnalysis),
    };
    final verifiedLabels = <String>{};
    for (final verification in aiModel?.scalpPhotoVerification ?? const []) {
      final label =
          labelsByAngle[verification['angle']?.toString().toLowerCase() ?? ''];
      if (label == null || !photos.containsKey(label)) continue;
      verifiedLabels.add(label);
      final status = switch (verification['status']?.toString()) {
        'hairDetected' => HairDetectionStatus.hairDetected,
        'notHair' => HairDetectionStatus.notHair,
        'lowClarity' => HairDetectionStatus.lowClarity,
        _ => HairDetectionStatus.verificationUnavailable,
      };
      results[label] = HairPhotoAnalysis(
        label: label,
        photoPath: photos[label]!,
        status: status,
        confidence: ((verification['confidence'] as num?)?.toDouble() ?? 0)
            .clamp(0, 1),
        message:
            verification['message']?.toString() ??
            _photoVerificationMessage(status),
        details: verification['details']?.toString() ?? '',
      );
    }
    for (final rawRecord in photoRecords.whereType<Map>()) {
      final angle = rawRecord['angle']?.toString().toLowerCase() ?? '';
      final label = labelsByAngle[angle];
      final rawStatus = rawRecord['verification_status']?.toString();
      if (label == null ||
          rawStatus == null ||
          rawStatus == 'pending' ||
          !photos.containsKey(label)) {
        continue;
      }
      final status = switch (rawStatus) {
        'hairDetected' => HairDetectionStatus.hairDetected,
        'notHair' => HairDetectionStatus.notHair,
        'lowClarity' => HairDetectionStatus.lowClarity,
        _ => HairDetectionStatus.verificationUnavailable,
      };
      verifiedLabels.add(label);
      results[label] = HairPhotoAnalysis(
        label: label,
        photoPath: photos[label]!,
        status: status,
        confidence:
            ((rawRecord['verification_confidence'] as num?)?.toDouble() ?? 0)
                .clamp(0, 1),
        message:
            rawRecord['verification_message']?.toString() ??
            _photoVerificationMessage(status),
        details: rawRecord['verification_details']?.toString() ?? '',
      );
    }
    if (markMissingUnavailable) {
      for (final entry in photos.entries) {
        if (verifiedLabels.contains(entry.key)) continue;
        results[entry.key] = HairPhotoAnalysis(
          label: entry.key,
          photoPath: entry.value,
          status: HairDetectionStatus.verificationUnavailable,
          confidence: 0,
          message: _photoVerificationMessage(
            HairDetectionStatus.verificationUnavailable,
          ),
          details: 'No usable visual verification result was returned.',
        );
      }
    }
    return results;
  }

  Map<String, String> _photosFromScalpPhotoRecords(
    List<dynamic> records,
    Map<String, String> existingPhotos,
  ) {
    const labelsByAngle = {
      'front': 'Front Hairline',
      'top': 'Crown / Top',
      'left': 'Left Side / Temple',
      'right': 'Right Side / Temple',
      'temples': 'Left Side / Temple',
      'back': 'Back Scalp',
    };
    if (records.isEmpty) return Map<String, String>.from(existingPhotos);
    final photos = <String, String>{};
    for (final rawRecord in records.whereType<Map>()) {
      final angle = rawRecord['angle']?.toString().toLowerCase() ?? '';
      final label = labelsByAngle[angle];
      final url =
          rawRecord['url']?.toString() ??
          rawRecord['photo_url']?.toString() ??
          rawRecord['image_url']?.toString();
      if (label != null) {
        final existing = existingPhotos[label];
        if (existing != null &&
            existing.isNotEmpty &&
            !existing.startsWith('http') &&
            File(existing).existsSync()) {
          photos[label] = existing;
        } else if (url != null && url.trim().isNotEmpty) {
          photos[label] = url.trim();
        }
      }
    }
    return photos;
  }

  String _photoVerificationMessage(
    HairDetectionStatus status,
  ) => switch (status) {
    HairDetectionStatus.hairDetected =>
      'Scalp and hair are visually present in this photo.',
    HairDetectionStatus.notHair => 'This photo does not appear to show a scalp. Choose a close-up scalp photo.',
    HairDetectionStatus.lowClarity =>
      'The scalp is too unclear to review. Choose a brighter, sharper photo.',
    HairDetectionStatus.personMismatch =>
      'Please review this photo and replace it if it is incorrect or unclear.',
    HairDetectionStatus.verificationUnavailable =>
      'Could not visually verify this photo. Please ask the clinic for help.',
    HairDetectionStatus.analyzing => 'Checking your photo…',
    HairDetectionStatus.awaitingAssessment =>
      'Your photo will be reviewed with the assessment.',
  };

  Future<void> _pollAiAssessmentStatus(
    String referenceNo,
    String token, {
    int maxAttempts = 2,
    Duration firstDelay = const Duration(seconds: 2),
  }) async {
    if (token.isEmpty ||
        referenceNo.isEmpty ||
        !_aiStatusPollingReferences.add(referenceNo)) {
      return;
    }
    try {
      final dioToUse =
          _dio ??
          DioClient(
            baseUrl: ApiEndpoints.backendBaseUrl,
            enableDebugLogging: false,
          ).dio;
      // Keep the automatic request budget bounded. A still-running job remains
      // visibly pending; it is not mislabeled as unavailable after this cap.
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        final delay = attempt == 0 ? firstDelay : const Duration(seconds: 4);
        if (delay > Duration.zero) await Future<void>.delayed(delay);
        if (isClosed ||
            state.referenceNo != referenceNo ||
            (state.isRetesting && !state.isSubmitted)) {
          return;
        }

        final response = await dioToUse.get<Map<String, dynamic>>(
          ApiEndpoints.hairTestAiAssessmentStatus(referenceNo),
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (isClosed ||
            state.referenceNo != referenceNo ||
            (state.isRetesting && !state.isSubmitted)) {
          return;
        }
        final payload = response.data?['data'];
        final status = payload is Map
            ? payload['status']?.toString() ?? 'processing'
            : 'processing';

        if (status == 'ready' &&
            payload is Map &&
            payload['ai_assessment'] is Map) {
          final aiModel = AiAssessmentModel.fromJson(
            Map<String, dynamic>.from(payload['ai_assessment'] as Map),
          );
          await _cache.put(_aiAssessmentKey, jsonEncode(aiModel.toJson()));
          await _cacheAssessmentResult(referenceNo, 'ready', aiModel);
          if (!isClosed &&
              (_sessionToken == token || _sessionToken == null) &&
              state.referenceNo == referenceNo &&
              !(state.isRetesting && !state.isSubmitted)) {
            emit(
              state.copyWith(
                aiAssessment: aiModel,
                aiAssessmentStatus: 'ready',
                isSubmitting: false,
                isSubmitted: true,
                photoAnalysis: _photoVerificationForAssessment(aiModel),
              ),
            );
          }
          return;
        }

        if (status == 'failed') {
          await _cacheAssessmentResult(
            referenceNo,
            'failed',
            _unavailableAiAssessment,
            markPhotosUnavailable: true,
          );
          if (!isClosed &&
              (_sessionToken == token || _sessionToken == null) &&
              state.referenceNo == referenceNo &&
              !(state.isRetesting && !state.isSubmitted)) {
            emit(
              state.copyWith(
                aiAssessment: _unavailableAiAssessment,
                aiAssessmentStatus: 'failed',
                assessmentStatus: 'ai_processing_failed',
                isSubmitting: false,
                isSubmitted: true,
                photoAnalysis: _photoVerificationForAssessment(
                  _unavailableAiAssessment,
                  markMissingUnavailable: true,
                ),
              ),
            );
          }
          return;
        }

        if (status == 'queued' || status == 'processing') {
          if (attempt == maxAttempts - 1) {
            if (!isClosed) {
              emit(
                state.copyWith(
                  aiAssessmentStatus: status,
                  isSubmitting: false,
                  isSubmitted: true,
                ),
              );
            }
            return;
          }
          continue;
        }

        // An unfamiliar or incomplete response is not proof that the AI job
        // failed. Preserve the assessment and let the patient check again.
        if (!isClosed) {
          emit(
            state.copyWith(
              aiAssessmentStatus: 'processing',
              isSubmitting: false,
              isSubmitted: true,
            ),
          );
        }
        return;
      }
    } catch (_) {
      if (!isClosed && state.referenceNo == referenceNo) {
        emit(
          state.copyWith(
            aiAssessmentStatus: state.aiAssessmentStatus == 'queued'
                ? 'queued'
                : 'processing',
            isSubmitting: false,
            isSubmitted: true,
          ),
        );
      }
    } finally {
      _aiStatusPollingReferences.remove(referenceNo);
    }
  }

  Map<String, String> _localPhotoPaths(Map<String, String> paths) => {
    for (final entry in paths.entries)
      if (entry.value.trim().isNotEmpty &&
          !entry.value.startsWith('http://') &&
          !entry.value.startsWith('https://'))
        entry.key: entry.value,
  };

  Future<Map<String, String>> _existingLocalPhotoPaths(dynamic value) async {
    if (value is! Map) return const {};
    final existing = <String, String>{};
    for (final entry in value.entries) {
      final label = entry.key.toString();
      final path = entry.value?.toString() ?? '';
      if (label.isEmpty ||
          path.isEmpty ||
          path.startsWith('http://') ||
          path.startsWith('https://')) {
        continue;
      }
      try {
        if (await File(path).exists()) existing[label] = path;
      } catch (_) {}
    }
    return existing;
  }

  Future<void> _cacheAssessmentResult(
    String referenceNo,
    String status,
    AiAssessmentModel aiModel, {
    bool markPhotosUnavailable = false,
  }) async {
    Map<String, dynamic> saved = {};
    final previous = _cache.getString(_submissionResultKey);
    if (previous != null && previous.isNotEmpty) {
      try {
        final decoded = jsonDecode(previous);
        if (decoded is Map) saved = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    final photoResults = aiModel.scalpPhotoVerification;
    final resultByFile = {
      for (final result in photoResults)
        result['file_name']?.toString() ?? '': result,
    };
    final rawTest = saved['test'];
    if (rawTest is Map) {
      final test = Map<String, dynamic>.from(rawTest);
      final rawPhotos = test['scalp_photos'];
      if (rawPhotos is List) {
        test['scalp_photos'] = rawPhotos.map((rawPhoto) {
          if (rawPhoto is! Map) return rawPhoto;
          final photo = Map<String, dynamic>.from(rawPhoto);
          final result = resultByFile[photo['file_name']?.toString() ?? ''];
          if (result != null) {
            photo['verification_status'] = result['status'];
            photo['verification_confidence'] = result['confidence'];
            photo['verification_message'] = result['message'];
            photo['verification_details'] = result['details'];
          } else if (markPhotosUnavailable) {
            photo['verification_status'] = 'verificationUnavailable';
            photo['verification_confidence'] = 0;
            photo['verification_message'] = _photoVerificationMessage(
              HairDetectionStatus.verificationUnavailable,
            );
          }
          return photo;
        }).toList();
      }
      test['ai_assessment'] = aiModel.toJson();
      test['ai_assessment_status'] = status;
      saved['test'] = test;
    }
    saved['reference_no'] = referenceNo;
    saved['ai_assessment_status'] = status;
    saved['ai_assessment'] = aiModel.toJson();
    await _cache.put(_submissionResultKey, jsonEncode(saved));
  }

  Future<bool> generatePersonalizedDietPlan() async {
    final ref = state.referenceNo;
    final token = _sessionToken;
    if (ref == null ||
        ref.isEmpty ||
        token == null ||
        token.isEmpty ||
        state.isGeneratingDietPlan) {
      return false;
    }
    emit(state.copyWith(isGeneratingDietPlan: true, clearDietPlanError: true));
    try {
      final dioToUse =
          _dio ??
          DioClient(
            baseUrl: ApiEndpoints.backendBaseUrl,
            enableDebugLogging: false,
          ).dio;
      final response = await dioToUse.post<Map<String, dynamic>>(
        ApiEndpoints.hairTestDietPlan(ref),
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final rawAi = response.data?['data']?['ai_assessment'];
      if (rawAi is! Map) throw StateError('Meal plan response is missing.');
      final aiModel = AiAssessmentModel.fromJson(
        Map<String, dynamic>.from(rawAi),
      );
      await _cache.put(_aiAssessmentKey, jsonEncode(aiModel.toJson()));
      if (!isClosed) {
        emit(
          state.copyWith(aiAssessment: aiModel, isGeneratingDietPlan: false),
        );
      }
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isGeneratingDietPlan: false,
            dietPlanError: 'The meal plan could not be created right now. Please try again.',
          ),
        );
      }
      return false;
    }
  }

  Future<bool> generatePersonalizedRoutine() async {
    final ref = state.referenceNo;
    final token = _sessionToken;
    if (ref == null ||
        ref.isEmpty ||
        token == null ||
        token.isEmpty ||
        state.isGeneratingRoutine) {
      return false;
    }
    emit(state.copyWith(isGeneratingRoutine: true, clearRoutineError: true));
    try {
      final dioToUse =
          _dio ??
          DioClient(
            baseUrl: ApiEndpoints.backendBaseUrl,
            enableDebugLogging: false,
          ).dio;
      final response = await dioToUse.post<Map<String, dynamic>>(
        ApiEndpoints.hairTestRoutine(ref),
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final rawAi = response.data?['data']?['ai_assessment'];
      if (rawAi is! Map) throw StateError('Care routine response is missing.');
      final aiModel = AiAssessmentModel.fromJson(
        Map<String, dynamic>.from(rawAi),
      );
      await _cache.put(_aiAssessmentKey, jsonEncode(aiModel.toJson()));
      if (!isClosed) {
        emit(state.copyWith(aiAssessment: aiModel, isGeneratingRoutine: false));
      }
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isGeneratingRoutine: false,
            routineError: 'The care routine could not be created right now. Please try again.',
          ),
        );
      }
      return false;
    }
  }

  Future<void> clearSavedAssessment() async {
    _deleteCachedPhotoFiles(state);
    for (final key in [
      _draftKey,
      _legacyDraftKey,
      _completedKey,
      _stageKey,
      _dandruffKey,
      _nameKey,
      _ageKey,
      _aiAssessmentKey,
      _submissionResultKey,
      'hair_test_draft_v2',
      'hair_test_draft_v1',
      'has_completed_hair_test',
      'has_skipped_hair_test',
      'hair_test_stage',
      'hair_test_dandruff',
      'hair_test_name',
      'hair_test_age',
      'hair_test_ai_assessment',
    ]) {
      await _cache.remove(key);
    }
    emit(const HairTestState());
  }
}
