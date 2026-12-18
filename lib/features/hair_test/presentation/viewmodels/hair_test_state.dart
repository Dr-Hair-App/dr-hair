import '../../domain/models/hair_photo_analysis.dart';
import '../../domain/models/ai_assessment_model.dart';

enum HairPhotoUploadStage { selecting, queued, preparing, uploading, checking }

class HairPhotoUploadStatus {
  const HairPhotoUploadStatus({required this.stage, this.progress});

  final HairPhotoUploadStage stage;
  final double? progress;
}

/// Holds the user's assessment answers and completion status.
class HairTestState {
  final int currentStep;
  final int totalSteps;
  final String? submissionKey;
  final String? submissionConflictReference;
  final String name;
  final String age;
  final String? selectedGender;
  final String? stage;
  final String? primaryConcern;
  final String? mainConcern;
  final String? recentEvents;
  final String? duration;
  final String? dandruff;
  final String? gutHealth;
  final String? stressLevel;
  final String? familyHistory;
  final String? hairFallTrend;
  final String? scalpSymptoms;
  final String? allergyStatus;
  final String allergyDetails;
  final String? currentMedicationsStatus;
  final String currentMedications;
  final String medicalConditions;
  final Map<String, String> photos;
  final Map<String, String> optimizedPhotos;
  final Map<String, HairPhotoAnalysis> photoAnalysis;
  final bool isSubmitted;
  final bool isCompleted;
  final bool isSubmitting;
  final double? uploadProgress;
  final String? referenceNo;
  final bool isRetesting;
  final bool isPickingImage;
  final Map<String, HairPhotoUploadStatus> photoUploads;
  final String? errorMessage;
  final List<Map<String, dynamic>> clinicalReports;
  final String assessmentStatus;
  final String aiAssessmentStatus;
  final Map<String, dynamic>? doctorCarePlan;
  final String? doctorReviewNote;
  final AiAssessmentModel? aiAssessment;
  final bool isGeneratingDietPlan;
  final String? dietPlanError;
  final bool isGeneratingRoutine;
  final String? routineError;
  final String? patientId;

  const HairTestState({
    this.currentStep = 0,
    this.totalSteps = 10,
    this.submissionKey,
    this.submissionConflictReference,
    this.name = '',
    this.age = '',
    this.selectedGender,
    this.stage,
    this.primaryConcern,
    this.mainConcern,
    this.recentEvents,
    this.duration,
    this.dandruff,
    this.gutHealth,
    this.stressLevel,
    this.familyHistory,
    this.hairFallTrend,
    this.scalpSymptoms,
    this.allergyStatus,
    this.allergyDetails = '',
    this.currentMedicationsStatus,
    this.currentMedications = '',
    this.medicalConditions = '',
    this.photos = const {},
    this.optimizedPhotos = const {},
    this.photoAnalysis = const {},
    this.isSubmitted = false,
    this.isCompleted = false,
    this.isSubmitting = false,
    this.uploadProgress,
    this.referenceNo,
    this.isRetesting = false,
    this.isPickingImage = false,
    this.photoUploads = const {},
    this.errorMessage,
    this.clinicalReports = const [],
    this.assessmentStatus = 'submitted',
    this.aiAssessmentStatus = 'idle',
    this.doctorCarePlan,
    this.doctorReviewNote,
    this.aiAssessment,
    this.isGeneratingDietPlan = false,
    this.dietPlanError,
    this.isGeneratingRoutine = false,
    this.routineError,
    this.patientId,
  });

  HairTestState copyWith({
    int? currentStep,
    int? totalSteps,
    String? submissionKey,
    bool clearSubmissionKey = false,
    String? submissionConflictReference,
    bool clearSubmissionConflictReference = false,
    String? name,
    String? age,
    String? selectedGender,
    String? stage,
    bool clearStage = false,
    String? primaryConcern,
    String? mainConcern,
    String? recentEvents,
    bool clearGenderAnswers = false,
    String? duration,
    String? dandruff,
    String? gutHealth,
    String? stressLevel,
    String? familyHistory,
    String? hairFallTrend,
    String? scalpSymptoms,
    String? allergyStatus,
    String? allergyDetails,
    String? currentMedicationsStatus,
    String? currentMedications,
    String? medicalConditions,
    Map<String, String>? photos,
    Map<String, String>? optimizedPhotos,
    Map<String, HairPhotoAnalysis>? photoAnalysis,
    bool? isSubmitted,
    bool? isCompleted,
    bool? isSubmitting,
    double? uploadProgress,
    bool clearUploadProgress = false,
    String? referenceNo,
    bool clearReferenceNo = false,
    bool? isRetesting,
    bool? isPickingImage,
    Map<String, HairPhotoUploadStatus>? photoUploads,
    String? errorMessage,
    bool clearErrorMessage = false,
    List<Map<String, dynamic>>? clinicalReports,
    String? assessmentStatus,
    String? aiAssessmentStatus,
    Map<String, dynamic>? doctorCarePlan,
    bool clearDoctorCarePlan = false,
    String? doctorReviewNote,
    bool clearDoctorReviewNote = false,
    AiAssessmentModel? aiAssessment,
    bool clearAiAssessment = false,
    bool? isGeneratingDietPlan,
    String? dietPlanError,
    bool clearDietPlanError = false,
    bool? isGeneratingRoutine,
    String? routineError,
    bool clearRoutineError = false,
    String? patientId,
    bool clearPatientId = false,
  }) {
    return HairTestState(
      currentStep: currentStep ?? this.currentStep,
      totalSteps: totalSteps ?? this.totalSteps,
      submissionKey: clearSubmissionKey
          ? null
          : submissionKey ?? this.submissionKey,
      submissionConflictReference: clearSubmissionConflictReference
          ? null
          : submissionConflictReference ?? this.submissionConflictReference,
      name: name ?? this.name,
      age: age ?? this.age,
      selectedGender: selectedGender ?? this.selectedGender,
      stage: clearStage ? null : stage ?? this.stage,
      primaryConcern: clearGenderAnswers
          ? null
          : primaryConcern ?? this.primaryConcern,
      mainConcern: clearGenderAnswers ? null : mainConcern ?? this.mainConcern,
      recentEvents: clearGenderAnswers
          ? null
          : recentEvents ?? this.recentEvents,
      duration: duration ?? this.duration,
      dandruff: dandruff ?? this.dandruff,
      gutHealth: gutHealth ?? this.gutHealth,
      stressLevel: stressLevel ?? this.stressLevel,
      familyHistory: familyHistory ?? this.familyHistory,
      hairFallTrend: hairFallTrend ?? this.hairFallTrend,
      scalpSymptoms: scalpSymptoms ?? this.scalpSymptoms,
      allergyStatus: allergyStatus ?? this.allergyStatus,
      allergyDetails: allergyDetails ?? this.allergyDetails,
      currentMedicationsStatus:
          currentMedicationsStatus ?? this.currentMedicationsStatus,
      currentMedications: currentMedications ?? this.currentMedications,
      medicalConditions: medicalConditions ?? this.medicalConditions,
      photos: photos ?? this.photos,
      optimizedPhotos: optimizedPhotos ?? this.optimizedPhotos,
      photoAnalysis: photoAnalysis ?? this.photoAnalysis,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      isCompleted: isCompleted ?? this.isCompleted,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      uploadProgress: clearUploadProgress
          ? null
          : uploadProgress ?? this.uploadProgress,
      referenceNo: clearReferenceNo ? null : referenceNo ?? this.referenceNo,
      isRetesting: isRetesting ?? this.isRetesting,
      isPickingImage: isPickingImage ?? this.isPickingImage,
      photoUploads: photoUploads ?? this.photoUploads,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
      clinicalReports: clinicalReports ?? this.clinicalReports,
      assessmentStatus: assessmentStatus ?? this.assessmentStatus,
      aiAssessmentStatus: aiAssessmentStatus ?? this.aiAssessmentStatus,
      doctorCarePlan: clearDoctorCarePlan
          ? null
          : doctorCarePlan ?? this.doctorCarePlan,
      doctorReviewNote: clearDoctorReviewNote
          ? null
          : doctorReviewNote ?? this.doctorReviewNote,
      aiAssessment: clearAiAssessment
          ? null
          : aiAssessment ?? this.aiAssessment,
      isGeneratingDietPlan: isGeneratingDietPlan ?? this.isGeneratingDietPlan,
      dietPlanError: clearDietPlanError
          ? null
          : dietPlanError ?? this.dietPlanError,
      isGeneratingRoutine: isGeneratingRoutine ?? this.isGeneratingRoutine,
      routineError: clearRoutineError
          ? null
          : routineError ?? this.routineError,
      patientId: clearPatientId ? null : patientId ?? this.patientId,
    );
  }

  String? getPhoto(String label) => photos[label];
  bool hasPhoto(String label) =>
      photos.containsKey(label) &&
      photos[label] != null &&
      photos[label]!.isNotEmpty;

  HairPhotoAnalysis? getAnalysis(String label) => photoAnalysis[label];

  static const List<String> requiredPhotoLabels = [
    'Front Hairline',
    'Crown / Top',
    'Left Side / Temple',
    'Right Side / Temple',
    'Back Scalp',
  ];

  bool get hasAllRequiredPhotos => requiredPhotoLabels.every((label) {
    if (hasPhoto(label)) return true;
    if (label == 'Left Side / Temple') {
      return hasPhoto('Side Profile / Temples') || hasPhoto('Side Profile');
    }
    if (label == 'Back Scalp') return hasPhoto('Back / Vertex');
    return false;
  });

  bool isPhotoConfirmed(String label, [List<String> aliases = const []]) {
    final allKeys = [label, ...aliases];
    for (final k in allKeys) {
      if (hasPhoto(k)) {
        final analysis = photoAnalysis[k];
        if (analysis != null && analysis.isHair) return true;
      }
    }
    return false;
  }

  bool get areAllPhotosConfirmed {
    final frontConfirmed = isPhotoConfirmed('Front Hairline', const [
      'photo_front',
      'front',
    ]);
    final topConfirmed = isPhotoConfirmed('Crown / Top', const [
      'photo_top',
      'top',
      'crown',
    ]);
    final leftConfirmed = isPhotoConfirmed('Left Side / Temple', const [
      'photo_left',
      'left',
      'Side Profile / Temples',
      'Side Profile',
    ]);
    final rightConfirmed = isPhotoConfirmed('Right Side / Temple', const [
      'photo_right',
      'right',
    ]);
    final backConfirmed = isPhotoConfirmed('Back Scalp', const [
      'photo_back',
      'back',
      'Back / Vertex',
    ]);
    return frontConfirmed &&
        topConfirmed &&
        leftConfirmed &&
        rightConfirmed &&
        backConfirmed;
  }

  bool get isAnalyzingPhoto =>
      isPickingImage ||
      photoUploads.isNotEmpty ||
      photoAnalysis.values.any((a) => a.isAnalyzing);
  bool get hasNonHairPhoto =>
      photoAnalysis.values.any((a) => a.status == HairDetectionStatus.notHair);
  bool get hasPersonMismatchPhoto => photoAnalysis.values.any(
    (a) => a.status == HairDetectionStatus.personMismatch,
  );
  bool get hasPhotoNeedingReview => photoAnalysis.values.any(
    (a) =>
        a.status == HairDetectionStatus.notHair ||
        a.status == HairDetectionStatus.lowClarity ||
        a.status == HairDetectionStatus.personMismatch,
  );
  bool get hasUnverifiedPhoto => photoAnalysis.values.any(
    (a) => a.status == HairDetectionStatus.verificationUnavailable,
  );

  /// Plain-language summary based on the answers selected by the user.
  String get assessmentSummary {
    final concern = primaryConcern?.trim();
    return stage ??
        (concern == null || concern.isEmpty ? 'Hair concern summary' : concern);
  }

  /// Title of the stage/concern for reports and summaries.
  String get stageTitle => assessmentSummary;

  /// Labels the patient's own selection without interpreting it as a diagnosis.
  String get stageDescription {
    return 'This is the concern you selected in your assessment. It has not been confirmed as a diagnosis.';
  }
}
