class AiRootCause {
  final String factor;
  final String severity;
  final String explanation;

  const AiRootCause({
    required this.factor,
    required this.severity,
    required this.explanation,
  });

  factory AiRootCause.fromJson(Map<String, dynamic> json) {
    return AiRootCause(
      factor: json['factor']?.toString() ?? '',
      severity: json['severity']?.toString() ?? '',
      explanation: json['explanation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'factor': factor,
    'severity': severity,
    'explanation': explanation,
  };
}

class AiDietPlan {
  final String summary;
  final List<String> foodsToEat;
  final List<String> foodsToAvoid;
  final String hydrationTarget;
  final List<String> keyNutrients;

  const AiDietPlan({
    this.summary = '',
    this.foodsToEat = const [],
    this.foodsToAvoid = const [],
    this.hydrationTarget = '',
    this.keyNutrients = const [],
  });

  factory AiDietPlan.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic val) {
      if (val is List) {
        return val.map((e) => e.toString()).toList();
      }
      return const [];
    }

    return AiDietPlan(
      summary: json['summary']?.toString() ?? '',
      foodsToEat: parseList(json['foods_to_eat']),
      foodsToAvoid: parseList(json['foods_to_avoid']),
      hydrationTarget: json['hydration_target']?.toString() ?? '',
      keyNutrients: parseList(json['key_nutrients']),
    );
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'foods_to_eat': foodsToEat,
    'foods_to_avoid': foodsToAvoid,
    'hydration_target': hydrationTarget,
    'key_nutrients': keyNutrients,
  };
}

class AiLifestyleGuidance {
  final String summary;
  final List<String> scalpCareTips;
  final List<String> oilingRules;
  final List<String> sleepAndStress;

  const AiLifestyleGuidance({
    this.summary = '',
    this.scalpCareTips = const [],
    this.oilingRules = const [],
    this.sleepAndStress = const [],
  });

  factory AiLifestyleGuidance.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic val) {
      if (val is List) {
        return val.map((e) => e.toString()).toList();
      }
      return const [];
    }

    return AiLifestyleGuidance(
      summary: json['summary']?.toString() ?? '',
      scalpCareTips: parseList(json['scalp_care_tips']),
      oilingRules: parseList(json['oiling_rules']),
      sleepAndStress: parseList(json['sleep_and_stress']),
    );
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'scalp_care_tips': scalpCareTips,
    'oiling_rules': oilingRules,
    'sleep_and_stress': sleepAndStress,
  };
}

class AiRegimenStep {
  final String step;
  final String instruction;

  const AiRegimenStep({required this.step, required this.instruction});

  factory AiRegimenStep.fromJson(Map<String, dynamic> json) {
    return AiRegimenStep(
      step: json['step']?.toString() ?? 'Daily',
      instruction: json['instruction']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'step': step, 'instruction': instruction};
}

class AiTargetProduct {
  final String name;
  final String category;
  final String reason;

  const AiTargetProduct({
    required this.name,
    required this.category,
    required this.reason,
  });

  factory AiTargetProduct.fromJson(Map<String, dynamic> json) {
    return AiTargetProduct(
      name: json['name']?.toString() ?? 'Dr. Hair Product',
      category: json['category']?.toString() ?? 'Hair Care',
      reason: json['reason']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'category': category,
    'reason': reason,
  };
}

class AiRecommendedRegimen {
  final String summary;
  final List<AiRegimenStep> dailySteps;
  final List<AiTargetProduct> targetProducts;

  const AiRecommendedRegimen({
    this.summary = '',
    this.dailySteps = const [],
    this.targetProducts = const [],
  });

  factory AiRecommendedRegimen.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['daily_steps'];
    final rawProducts = json['target_products'];

    return AiRecommendedRegimen(
      summary: json['summary']?.toString() ?? '',
      dailySteps: rawSteps is List
          ? rawSteps
                .whereType<Map>()
                .map(
                  (m) => AiRegimenStep.fromJson(Map<String, dynamic>.from(m)),
                )
                .toList()
          : const [],
      targetProducts: rawProducts is List
          ? rawProducts
                .whereType<Map>()
                .map(
                  (m) => AiTargetProduct.fromJson(Map<String, dynamic>.from(m)),
                )
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'daily_steps': dailySteps.map((s) => s.toJson()).toList(),
    'target_products': targetProducts.map((p) => p.toJson()).toList(),
  };
}

class AiVisualFinding {
  final String area;
  final String observation;
  final bool notInQuestionnaire;
  final String severity;
  final String note;

  const AiVisualFinding({
    required this.area,
    required this.observation,
    this.notInQuestionnaire = false,
    this.severity = 'Moderate',
    this.note = '',
  });

  factory AiVisualFinding.fromJson(Map<String, dynamic> json) {
    return AiVisualFinding(
      area: json['area']?.toString() ?? 'Scalp',
      observation: json['observation']?.toString() ?? '',
      notInQuestionnaire: json['not_in_questionnaire'] == true,
      severity: json['severity']?.toString() ?? 'Moderate',
      note: json['note']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'area': area,
    'observation': observation,
    'not_in_questionnaire': notInQuestionnaire,
    'severity': severity,
    'note': note,
  };
}

class AiVisualObservations {
  final String summary;
  final bool hasUnreportedFindings;
  final List<AiVisualFinding> findings;

  const AiVisualObservations({
    this.summary = '',
    this.hasUnreportedFindings = false,
    this.findings = const [],
  });

  factory AiVisualObservations.fromJson(Map<String, dynamic> json) {
    final rawFindings = json['findings'];
    final findings = rawFindings is List
        ? rawFindings
              .whereType<Map>()
              .map(
                (m) => AiVisualFinding.fromJson(Map<String, dynamic>.from(m)),
              )
              .where((f) => f.observation.trim().isNotEmpty)
              .toList()
        : const <AiVisualFinding>[];
    return AiVisualObservations(
      summary: json['summary']?.toString() ?? '',
      hasUnreportedFindings:
          json['has_unreported_findings'] == true ||
          findings.any((f) => f.notInQuestionnaire),
      findings: findings,
    );
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'has_unreported_findings': hasUnreportedFindings,
    'findings': findings.map((f) => f.toJson()).toList(),
  };
}

class AiBookingCta {
  final bool enabled;
  final String type;
  final String label;
  final String reason;

  const AiBookingCta({
    this.enabled = false,
    this.type = '',
    this.label = '',
    this.reason = '',
  });

  factory AiBookingCta.fromJson(Map<String, dynamic> json) {
    return AiBookingCta(
      enabled: json['enabled'] == true,
      type: json['type']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'type': type,
    'label': label,
    'reason': reason,
  };
}

class AiRecommendedKit {
  final String kitName;
  final String carePath;
  final int itemCount;
  final double totalPrice;
  final double totalCompareAtPrice;
  final double savings;
  final String summary;
  final List<Map<String, dynamic>> items;

  const AiRecommendedKit({
    this.kitName = 'Personalized Hair Care Kit',
    this.carePath = 'product_kit',
    this.itemCount = 0,
    this.totalPrice = 0,
    this.totalCompareAtPrice = 0,
    this.savings = 0,
    this.summary = '',
    this.items = const [],
  });

  factory AiRecommendedKit.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
        : const <Map<String, dynamic>>[];
    return AiRecommendedKit(
      kitName: json['kit_name']?.toString() ?? 'Personalized Hair Care Kit',
      carePath: json['care_path']?.toString() ?? 'product_kit',
      itemCount: int.tryParse(json['item_count']?.toString() ?? '') ??
          items.length,
      totalPrice: double.tryParse(json['total_price']?.toString() ?? '') ?? 0,
      totalCompareAtPrice:
          double.tryParse(json['total_compare_at_price']?.toString() ?? '') ??
          0,
      savings: double.tryParse(json['savings']?.toString() ?? '') ?? 0,
      summary: json['summary']?.toString() ?? '',
      items: items,
    );
  }

  Map<String, dynamic> toJson() => {
    'kit_name': kitName,
    'care_path': carePath,
    'item_count': itemCount,
    'total_price': totalPrice,
    'total_compare_at_price': totalCompareAtPrice,
    'savings': savings,
    'summary': summary,
    'items': items,
  };
}

class AiAssessmentModel {
  final int? scalpHealthScore;
  final String stageClassification;
  final String summary;
  final List<AiRootCause> rootCauses;
  final AiDietPlan dietPlan;
  final AiLifestyleGuidance lifestyleGuidance;
  final AiRecommendedRegimen recommendedRegimen;
  final String nextStepType;
  final String nextStepReason;
  final String carePath;
  final AiBookingCta bookingCta;
  final AiVisualObservations visualObservations;
  final AiRecommendedKit? recommendedKit;
  final bool isAvailable;
  final bool isCritical;
  final String? patientId;
  final String? patientCode;
  final String generatedBy;
  final String? generatedAt;
  final List<Map<String, dynamic>> availableProducts;
  final String productAvailabilityStatus;
  final bool shopEnabled;
  final Map<String, dynamic>? customMealPlan;
  final Map<String, dynamic>? customRoutine;
  final bool requiresClinician;
  final List<Map<String, dynamic>> scalpPhotoVerification;
  final String aiStatus;

  const AiAssessmentModel({
    this.scalpHealthScore,
    this.stageClassification = '',
    this.summary = '',
    this.rootCauses = const [],
    this.dietPlan = const AiDietPlan(),
    this.lifestyleGuidance = const AiLifestyleGuidance(),
    this.recommendedRegimen = const AiRecommendedRegimen(),
    this.nextStepType = '',
    this.nextStepReason = '',
    this.carePath = 'product_kit',
    this.bookingCta = const AiBookingCta(),
    this.visualObservations = const AiVisualObservations(),
    this.recommendedKit,
    this.isAvailable = true,
    this.isCritical = false,
    this.patientId,
    this.patientCode,
    this.generatedBy = 'Dr. Hair Assistant',
    this.generatedAt,
    this.availableProducts = const [],
    this.productAvailabilityStatus = 'checked',
    this.shopEnabled = false,
    this.customMealPlan,
    this.customRoutine,
    this.requiresClinician = false,
    this.scalpPhotoVerification = const [],
    this.aiStatus = 'available',
  });

  factory AiAssessmentModel.fromJson(Map<String, dynamic> json) {
    final rawCauses = json['root_causes'];
    final nextStep = json['next_step_recommendation'];
    final generator = json['generated_by']?.toString() ?? '';
    final statusRequiresClinician =
        json['ai_status']?.toString() == 'clinician_review_required';
    final legacyStage = json['stage_classification']?.toString() ?? '';
    final nextStepType = nextStep is Map
        ? (nextStep['type']?.toString() == 'doctor_appointment'
              ? 'doctor_appointment'
              : nextStep['type']?.toString() == 'unavailable'
              ? 'unavailable'
              : 'products')
        : RegExp(
            r'stage\s*[- ]?\s*[45]|patchy',
            caseSensitive: false,
          ).hasMatch(legacyStage)
        ? 'doctor_appointment'
        : '';
    final isCritical =
        (nextStep is Map && nextStep['is_critical'] == true) ||
        nextStepType == 'doctor_appointment' ||
        statusRequiresClinician;
    final requiresClinician = statusRequiresClinician || isCritical;
    final rawAiStatus =
        json['ai_status']?.toString().toLowerCase().trim() ?? '';
    final isAvailable =
        rawAiStatus != 'unavailable' &&
        rawAiStatus != 'not_available' &&
        rawAiStatus != 'failed' &&
        rawAiStatus != 'queued' &&
        rawAiStatus != 'processing' &&
        generator != 'unavailable';
    final aiStatus = rawAiStatus.isNotEmpty
        ? rawAiStatus
        : (statusRequiresClinician
              ? 'clinician_review_required'
              : (isAvailable ? 'available' : 'unavailable'));
    final regimen = json['recommended_regimen'] is Map
        ? AiRecommendedRegimen.fromJson(
            Map<String, dynamic>.from(json['recommended_regimen']),
          )
        : const AiRecommendedRegimen();
    final availability = json['product_availability'] is Map
        ? Map<String, dynamic>.from(json['product_availability'])
        : const <String, dynamic>{};

    final parsedScore = int.tryParse(
      json['scalp_health_score']?.toString() ?? '',
    );
    final scalpHealthScore = isAvailable ? parsedScore : null;

    final parsedStage = json['stage_classification']?.toString();
    final stageClassification = isAvailable
        ? ((parsedStage != null && parsedStage.isNotEmpty) ? parsedStage : '')
        : '';

    return AiAssessmentModel(
      scalpHealthScore: scalpHealthScore,
      stageClassification: stageClassification,
      summary: isAvailable ? (json['summary']?.toString() ?? '') : '',
      rootCauses: isAvailable && rawCauses is List
          ? rawCauses
                .whereType<Map>()
                .map((m) => AiRootCause.fromJson(Map<String, dynamic>.from(m)))
                .where((cause) => cause.factor.trim().isNotEmpty)
                .toList()
          : const [],
      dietPlan: isAvailable && json['diet_plan'] is Map
          ? AiDietPlan.fromJson(Map<String, dynamic>.from(json['diet_plan']))
          : const AiDietPlan(),
      lifestyleGuidance: isAvailable && json['lifestyle_guidance'] is Map
          ? AiLifestyleGuidance.fromJson(
              Map<String, dynamic>.from(json['lifestyle_guidance']),
            )
          : const AiLifestyleGuidance(),
      recommendedRegimen: (!isAvailable || isCritical)
          ? AiRecommendedRegimen(
              summary: isAvailable ? regimen.summary : '',
              dailySteps: isAvailable ? regimen.dailySteps : const [],
            )
          : regimen,
      nextStepType: nextStepType,
      nextStepReason: nextStep is Map
          ? nextStep['reason']?.toString() ?? ''
          : '',
      carePath: nextStep is Map && nextStep['care_path'] != null
          ? nextStep['care_path'].toString()
          : (requiresClinician ? 'doctor_consultation' : 'product_kit'),
      bookingCta: nextStep is Map && nextStep['booking_cta'] is Map
          ? AiBookingCta.fromJson(
              Map<String, dynamic>.from(nextStep['booking_cta']),
            )
          : const AiBookingCta(),
      visualObservations: json['visual_observations'] is Map
          ? AiVisualObservations.fromJson(
              Map<String, dynamic>.from(json['visual_observations']),
            )
          : const AiVisualObservations(),
      recommendedKit: json['recommended_kit'] is Map
          ? AiRecommendedKit.fromJson(
              Map<String, dynamic>.from(json['recommended_kit']),
            )
          : null,
      isAvailable: isAvailable,
      isCritical: isCritical,
      patientId:
          json['patient_id']?.toString() ?? json['patientId']?.toString(),
      patientCode:
          json['patient_code']?.toString() ?? json['patientCode']?.toString(),
      generatedBy: generator.isNotEmpty ? generator : 'Dr. Hair Assistant',
      generatedAt: json['generated_at']?.toString(),
      availableProducts: json['available_products'] is List
          ? (json['available_products'] as List)
                .whereType<Map>()
                .map((product) => Map<String, dynamic>.from(product))
                .toList()
          : const [],
      productAvailabilityStatus:
          availability['status']?.toString() ?? 'checked',
      shopEnabled: availability['shop_enabled'] == true,
      customMealPlan: json['custom_meal_plan'] is Map
          ? Map<String, dynamic>.from(json['custom_meal_plan'])
          : null,
      customRoutine: json['custom_routine'] is Map
          ? Map<String, dynamic>.from(json['custom_routine'])
          : null,
      requiresClinician: requiresClinician,
      scalpPhotoVerification: json['scalp_photo_verification'] is List
          ? (json['scalp_photo_verification'] as List)
                .whereType<Map>()
                .map((photo) => Map<String, dynamic>.from(photo))
                .toList()
          : const [],
      aiStatus: aiStatus,
    );
  }

  Map<String, dynamic> toJson() => {
    'scalp_health_score': scalpHealthScore,
    'stage_classification': stageClassification,
    'summary': summary,
    'root_causes': rootCauses.map((c) => c.toJson()).toList(),
    'diet_plan': dietPlan.toJson(),
    'lifestyle_guidance': lifestyleGuidance.toJson(),
    'recommended_regimen': recommendedRegimen.toJson(),
    'next_step_recommendation': {
      'type': nextStepType,
      'care_path': carePath,
      'is_critical': isCritical,
      'reason': nextStepReason,
      'booking_cta': bookingCta.toJson(),
    },
    'visual_observations': visualObservations.toJson(),
    if (recommendedKit != null) 'recommended_kit': recommendedKit!.toJson(),
    'ai_status': requiresClinician ? 'clinician_review_required' : aiStatus,
    if (patientId != null) 'patient_id': patientId,
    if (patientCode != null) 'patient_code': patientCode,
    'generated_by': generatedBy,
    'generated_at': generatedAt,
    'available_products': availableProducts,
    'product_availability': {
      'status': productAvailabilityStatus,
      'shop_enabled': shopEnabled,
    },
    if (customMealPlan != null) 'custom_meal_plan': customMealPlan,
    if (customRoutine != null) 'custom_routine': customRoutine,
    'scalp_photo_verification': scalpPhotoVerification,
  };
}
