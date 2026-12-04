/// Classification status for an uploaded scalp or hair photo.
enum HairDetectionStatus {
  analyzing,
  hairDetected,
  notHair,
  lowClarity,
  personMismatch,
  verificationUnavailable,
  awaitingAssessment,
}

/// Analysis result for an uploaded hair/scalp photo.
class HairPhotoAnalysis {
  final String label;
  final String photoPath;
  final HairDetectionStatus status;
  final double confidence;
  final String message;
  final String details;
  final String? assetUrl;

  const HairPhotoAnalysis({
    required this.label,
    required this.photoPath,
    required this.status,
    required this.confidence,
    required this.message,
    required this.details,
    this.assetUrl,
  });

  bool get isHair => status == HairDetectionStatus.hairDetected;
  bool get isAnalyzing => status == HairDetectionStatus.analyzing;
  bool get isNotHair => status == HairDetectionStatus.notHair;
  bool get isLowClarity => status == HairDetectionStatus.lowClarity;
  bool get isPersonMismatch => status == HairDetectionStatus.personMismatch;
  bool get isVerificationUnavailable =>
      status == HairDetectionStatus.verificationUnavailable;

  Map<String, dynamic> toJson() => {
    'label': label,
    'photoPath': photoPath,
    'status': status.name,
    'confidence': confidence,
    'message': message,
    'details': details,
    if (assetUrl != null) 'assetUrl': assetUrl,
  };

  factory HairPhotoAnalysis.fromJson(Map<String, dynamic> json) {
    if (json['status'] == 'personMismatch') {
      return HairPhotoAnalysis(
        label: json['label'] as String? ?? 'Scalp',
        photoPath: json['photoPath'] as String? ?? '',
        status: HairDetectionStatus.verificationUnavailable,
        confidence: 0,
        message: 'The photo check could not be completed. Please retry.',
        details: '',
      );
    }
    return HairPhotoAnalysis(
      label: json['label'] as String? ?? 'Scalp',
      photoPath: json['photoPath'] as String? ?? '',
      status: HairDetectionStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => HairDetectionStatus.verificationUnavailable,
      ),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      message: json['message'] as String? ?? '',
      details: json['details'] as String? ?? '',
      assetUrl: json['assetUrl'] as String?,
    );
  }
}
