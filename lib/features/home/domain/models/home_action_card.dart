class HomeActionCard {
  final String id;
  final String type;
  final int priority;
  final String title;
  final String body;
  final String actionLabel;
  final String? destinationRoute;
  final String? destinationType;
  final String? entityId;
  final String? whyShown;
  final List<Map<String, dynamic>> products;
  final DateTime? createdAt;

  const HomeActionCard({
    required this.id,
    required this.type,
    required this.priority,
    required this.title,
    required this.body,
    required this.actionLabel,
    this.destinationRoute,
    this.destinationType,
    this.entityId,
    this.whyShown,
    this.products = const [],
    this.createdAt,
  });

  factory HomeActionCard.fromJson(Map<String, dynamic> json) {
    final dest = json['destination'] is Map ? json['destination'] as Map : null;
    final rawProducts = json['products'];
    final productList = rawProducts is List
        ? rawProducts
              .whereType<Map>()
              .map((p) => Map<String, dynamic>.from(p))
              .toList()
        : const <Map<String, dynamic>>[];

    DateTime? parsedDate;
    final dateStr = json['created_at']?.toString();
    if (dateStr != null && dateStr.isNotEmpty) {
      parsedDate = DateTime.tryParse(dateStr);
    }

    return HomeActionCard(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      priority: int.tryParse(json['priority']?.toString() ?? '') ?? 99,
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      actionLabel: json['action_label']?.toString() ?? 'View',
      destinationRoute: dest?['route']?.toString(),
      destinationType: dest?['type']?.toString(),
      entityId: json['entity_id']?.toString() ?? dest?['entity_id']?.toString(),
      whyShown: json['why_shown']?.toString(),
      products: productList,
      createdAt: parsedDate,
    );
  }

  bool get isClinicianUrgent => type == 'clinician_urgent';
  bool get isPendingAssessment => type == 'pending_assessment';
  bool get isPendingAppointment => type == 'pending_appointment';
  bool get isSharedReport => type == 'shared_report';
  bool get isCarePlan => type == 'care_plan';
  bool get isProductSuggestions => type == 'product_suggestions';
  bool get isAppointmentSuggestion => type == 'appointment_suggestion';
  bool get isRoutineProgress => type == 'routine_progress';
}

class HomeAssessmentSummary {
  final String id;
  final String referenceNo;
  final String status;
  final bool isReviewed;
  final bool isUnderReview;
  final bool requiresClinician;
  final bool doctorReviewComplete;
  final bool aiReviewComplete;
  final bool assessmentReviewComplete;
  final bool showExpertReviewCard;
  final bool showTodayCard;
  final int? scalpHealthScore;
  final String? hairLossStage;
  final String? hairLossType;
  final String? doctorName;
  final String? doctorReviewNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  const HomeAssessmentSummary({
    required this.id,
    required this.referenceNo,
    required this.status,
    this.isReviewed = false,
    this.isUnderReview = false,
    this.requiresClinician = false,
    this.doctorReviewComplete = false,
    this.aiReviewComplete = false,
    this.assessmentReviewComplete = false,
    this.showExpertReviewCard = false,
    this.showTodayCard = false,
    this.scalpHealthScore,
    this.hairLossStage,
    this.hairLossType,
    this.doctorName,
    this.doctorReviewNote,
    this.createdAt,
    this.reviewedAt,
  });

  factory HomeAssessmentSummary.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      return DateTime.tryParse(val.toString());
    }

    return HomeAssessmentSummary(
      id: json['id']?.toString() ?? '',
      referenceNo: json['reference_no']?.toString() ?? '',
      status: json['status']?.toString() ?? 'submitted',
      isReviewed: json['is_reviewed'] == true,
      isUnderReview: json['is_under_review'] == true,
      requiresClinician: json['requires_clinician'] == true,
      doctorReviewComplete: json['doctor_review_complete'] == true,
      aiReviewComplete: json['ai_review_complete'] == true,
      assessmentReviewComplete: json['assessment_review_complete'] == true,
      showExpertReviewCard: json['show_expert_review_card'] == true,
      showTodayCard: json['show_today_card'] == true,
      scalpHealthScore: int.tryParse(json['scalp_health_score']?.toString() ?? ''),
      hairLossStage: json['hair_loss_stage']?.toString(),
      hairLossType: json['hair_loss_type']?.toString(),
      doctorName: json['doctor_name']?.toString(),
      doctorReviewNote: json['doctor_review_note']?.toString(),
      createdAt: parseDate(json['created_at']),
      reviewedAt: parseDate(json['reviewed_at']),
    );
  }
}

class HomeReportsSummary {
  final int totalCount;
  final int sharedCount;
  final String? latestSharedId;
  final String? latestSharedTitle;
  final DateTime? latestSharedAt;
  final bool hasNewReport;

  const HomeReportsSummary({
    this.totalCount = 0,
    this.sharedCount = 0,
    this.latestSharedId,
    this.latestSharedTitle,
    this.latestSharedAt,
    this.hasNewReport = false,
  });

  factory HomeReportsSummary.fromJson(Map<String, dynamic> json) {
    return HomeReportsSummary(
      totalCount: int.tryParse(json['total_count']?.toString() ?? '') ?? 0,
      sharedCount: int.tryParse(json['shared_count']?.toString() ?? '') ?? 0,
      latestSharedId: json['latest_shared_id']?.toString(),
      latestSharedTitle: json['latest_shared_title']?.toString(),
      latestSharedAt: json['latest_shared_at'] != null
          ? DateTime.tryParse(json['latest_shared_at'].toString())
          : null,
      hasNewReport: json['has_new_report'] == true,
    );
  }
}

class HomeReminder {
  final String id;
  final String type;
  final String title;
  final String message;
  final String? actionRoute;
  final String priority;

  const HomeReminder({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.actionRoute,
    this.priority = 'medium',
  });

  factory HomeReminder.fromJson(Map<String, dynamic> json) {
    return HomeReminder(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      actionRoute: json['action_route']?.toString(),
      priority: json['priority']?.toString() ?? 'medium',
    );
  }
}

class HomeSummaryData {
  final List<HomeActionCard> actionCards;
  final HomeAssessmentSummary? assessment;
  final bool hasCompletedAssessment;
  final String assessmentStatus;
  final bool isReviewed;
  final bool isUnderReview;
  final bool showExpertReviewCard;
  final bool showTodayCard;
  final bool hasActiveCarePlan;
  final int sharedReportsCount;
  final int upcomingAppointmentsCount;
  final bool shopEnabled;
  final bool clinicAppointmentEnabled;
  final Map<String, dynamic>? latestReport;
  final HomeReportsSummary? reportsSummary;
  final List<HomeReminder> reminders;

  const HomeSummaryData({
    this.actionCards = const [],
    this.assessment,
    this.hasCompletedAssessment = false,
    this.assessmentStatus = 'none',
    this.isReviewed = false,
    this.isUnderReview = false,
    this.showExpertReviewCard = false,
    this.showTodayCard = false,
    this.hasActiveCarePlan = false,
    this.sharedReportsCount = 0,
    this.upcomingAppointmentsCount = 0,
    this.shopEnabled = true,
    this.clinicAppointmentEnabled = true,
    this.latestReport,
    this.reportsSummary,
    this.reminders = const [],
  });

  HomeSummaryData copyWith({
    List<HomeActionCard>? actionCards,
    HomeAssessmentSummary? assessment,
    bool clearAssessment = false,
    Map<String, dynamic>? latestReport,
    bool clearLatestReport = false,
    HomeReportsSummary? reportsSummary,
    List<HomeReminder>? reminders,
  }) => HomeSummaryData(
    actionCards: actionCards ?? this.actionCards,
    assessment: clearAssessment ? null : (assessment ?? this.assessment),
    hasCompletedAssessment: hasCompletedAssessment,
    assessmentStatus: assessmentStatus,
    isReviewed: isReviewed,
    isUnderReview: isUnderReview,
    showExpertReviewCard: showExpertReviewCard,
    showTodayCard: showTodayCard,
    hasActiveCarePlan: hasActiveCarePlan,
    sharedReportsCount: sharedReportsCount,
    upcomingAppointmentsCount: upcomingAppointmentsCount,
    shopEnabled: shopEnabled,
    clinicAppointmentEnabled: clinicAppointmentEnabled,
    latestReport: clearLatestReport ? null : (latestReport ?? this.latestReport),
    reportsSummary: reportsSummary ?? this.reportsSummary,
    reminders: reminders ?? this.reminders,
  );

  factory HomeSummaryData.fromJson(Map<String, dynamic> json) {
    final rawCards = json['action_cards'];
    final cards = rawCards is List
        ? rawCards
              .whereType<Map>()
              .map((c) => HomeActionCard.fromJson(Map<String, dynamic>.from(c)))
              .toList()
        : const <HomeActionCard>[];

    final rawReport = json['latest_report'];
    final report = rawReport is Map<String, dynamic>
        ? rawReport
        : rawReport is Map
            ? Map<String, dynamic>.from(rawReport)
            : null;

    final rawAssessment = json['assessment'];
    final assessment = rawAssessment is Map<String, dynamic>
        ? HomeAssessmentSummary.fromJson(rawAssessment)
        : rawAssessment is Map
            ? HomeAssessmentSummary.fromJson(Map<String, dynamic>.from(rawAssessment))
            : null;

    final rawReportsSummary = json['reports_summary'];
    final reportsSummary = rawReportsSummary is Map<String, dynamic>
        ? HomeReportsSummary.fromJson(rawReportsSummary)
        : rawReportsSummary is Map
            ? HomeReportsSummary.fromJson(Map<String, dynamic>.from(rawReportsSummary))
            : null;

    final rawReminders = json['reminders'];
    final reminders = rawReminders is List
        ? rawReminders
            .whereType<Map>()
            .map((r) => HomeReminder.fromJson(Map<String, dynamic>.from(r)))
            .toList()
        : const <HomeReminder>[];

    final status = json['patient_status'] is Map
        ? json['patient_status'] as Map
        : null;
    final flags = json['feature_flags'] is Map
        ? json['feature_flags'] as Map
        : null;

    final isReviewed = assessment?.isReviewed ?? (status?['is_reviewed'] == true);
    final isUnderReview = assessment?.isUnderReview ?? (status?['is_under_review'] == true);
    final assessmentReviewComplete = assessment?.assessmentReviewComplete ??
        (status?['assessment_review_complete'] == true || isReviewed);
    final hasCompleted = (status?['has_completed_assessment'] == true) || assessment != null;
    final showExpertCard = assessment?.showExpertReviewCard ??
        (status?['show_expert_review_card'] == true || (hasCompleted && !assessmentReviewComplete));
    final showToday = assessment?.showTodayCard ??
        (status?['show_today_card'] == true || (hasCompleted && assessmentReviewComplete));

    return HomeSummaryData(
      actionCards: cards,
      assessment: assessment,
      hasCompletedAssessment: hasCompleted,
      assessmentStatus: assessment?.status ?? status?['assessment_status']?.toString() ?? 'none',
      isReviewed: isReviewed,
      isUnderReview: isUnderReview,
      showExpertReviewCard: showExpertCard,
      showTodayCard: showToday,
      hasActiveCarePlan: status?['has_active_care_plan'] == true,
      sharedReportsCount:
          int.tryParse(status?['shared_reports_count']?.toString() ?? '') ??
          reportsSummary?.sharedCount ??
          0,
      upcomingAppointmentsCount:
          int.tryParse(
            status?['upcoming_appointments_count']?.toString() ?? '',
          ) ??
          0,
      shopEnabled: flags?['shop_enabled'] != false,
      clinicAppointmentEnabled: flags?['clinic_appointment_enabled'] != false,
      latestReport: report,
      reportsSummary: reportsSummary,
      reminders: reminders,
    );
  }
}
