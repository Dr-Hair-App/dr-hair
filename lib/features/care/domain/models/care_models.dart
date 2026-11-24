import 'package:material_ui/material_ui.dart';

/// Represents a photo check-in entry for scalp and hair progression tracking.
class ProgressCheckIn {
  final String id;
  final DateTime date;
  final String imagePath;
  final String? frontImagePath;
  final String? backImagePath;
  final String? topImagePath;
  final String scalpRegion;
  final String sheddingLevel;
  final String notes;
  final int densityRating;
  final bool isDoctorReviewed;
  final String? doctorNote;

  static List<ProgressCheckIn> get sampleFixtures => [
    ProgressCheckIn(
      id: 'demo_ci_1',
      date: DateTime.now().subtract(const Duration(days: 4)),
      imagePath: 'https://images.unsplash.com/photo-1622253692010-333f2da6031d?q=80&w=600',
      scalpRegion: 'Crown / Vertex',
      sheddingLevel: 'Low / Normal',
      notes: 'Sample baseline checkin for development fixture.',
      densityRating: 4,
      isDoctorReviewed: false,
    ),
  ];

  const ProgressCheckIn({
    required this.id,
    required this.date,
    required this.imagePath,
    this.frontImagePath,
    this.backImagePath,
    this.topImagePath,
    required this.scalpRegion,
    required this.sheddingLevel,
    this.notes = '',
    this.densityRating = 4,
    this.isDoctorReviewed = false,
    this.doctorNote,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'imagePath': imagePath,
    'frontImagePath': frontImagePath,
    'backImagePath': backImagePath,
    'topImagePath': topImagePath,
    'scalpRegion': scalpRegion,
    'sheddingLevel': sheddingLevel,
    'notes': notes,
    'densityRating': densityRating,
    'isDoctorReviewed': isDoctorReviewed,
    'doctorNote': doctorNote,
  };

  factory ProgressCheckIn.fromJson(Map<String, dynamic> json) =>
      ProgressCheckIn(
        id: json['id'] as String? ?? '',
        date:
            DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        imagePath: json['imagePath'] as String? ?? '',
        frontImagePath: json['frontImagePath'] as String?,
        backImagePath: json['backImagePath'] as String?,
        topImagePath: json['topImagePath'] as String?,
        scalpRegion: json['scalpRegion'] as String? ?? 'Scalp',
        sheddingLevel: json['sheddingLevel'] as String? ?? 'Not recorded',
        notes: json['notes'] as String? ?? '',
        densityRating: (json['densityRating'] as num?)?.toInt() ?? 3,
        isDoctorReviewed: json['isDoctorReviewed'] as bool? ?? false,
        doctorNote: json['doctorNote'] as String?,
      );

  String get effectiveFrontImage => frontImagePath ?? imagePath;
  String get effectiveTopImage => topImagePath ?? imagePath;
  String get effectiveBackImage => backImagePath ?? imagePath;

  ProgressCheckIn copyWith({
    String? id,
    DateTime? date,
    String? imagePath,
    String? frontImagePath,
    String? backImagePath,
    String? topImagePath,
    String? scalpRegion,
    String? sheddingLevel,
    String? notes,
    int? densityRating,
    bool? isDoctorReviewed,
    String? doctorNote,
  }) {
    return ProgressCheckIn(
      id: id ?? this.id,
      date: date ?? this.date,
      imagePath: imagePath ?? this.imagePath,
      frontImagePath: frontImagePath ?? this.frontImagePath,
      backImagePath: backImagePath ?? this.backImagePath,
      topImagePath: topImagePath ?? this.topImagePath,
      scalpRegion: scalpRegion ?? this.scalpRegion,
      sheddingLevel: sheddingLevel ?? this.sheddingLevel,
      notes: notes ?? this.notes,
      densityRating: densityRating ?? this.densityRating,
      isDoctorReviewed: isDoctorReviewed ?? this.isDoctorReviewed,
      doctorNote: doctorNote ?? this.doctorNote,
    );
  }
}

/// Represents an interactive daily task in the hair care regimen.
class RoutineTask {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String timeOfDay;
  final String createdBy;
  final bool isCompleted;
  final bool isSkipped;
  final String skipReason;

  const RoutineTask({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.timeOfDay,
    this.createdBy = 'clinician',
    this.isCompleted = false,
    this.isSkipped = false,
    this.skipReason = '',
  });

  RoutineTask copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? category,
    String? timeOfDay,
    String? createdBy,
    bool? isCompleted,
    bool? isSkipped,
    String? skipReason,
  }) {
    return RoutineTask(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      createdBy: createdBy ?? this.createdBy,
      isCompleted: isCompleted ?? this.isCompleted,
      isSkipped: isSkipped ?? this.isSkipped,
      skipReason: skipReason ?? this.skipReason,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'category': category,
      'timeOfDay': timeOfDay,
      'createdBy': createdBy,
      'isCompleted': isCompleted,
      'isSkipped': isSkipped,
      'skipReason': skipReason,
    };
  }

  factory RoutineTask.fromJson(Map<String, dynamic> json) {
    return RoutineTask(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      category: json['category'] as String? ?? '',
      timeOfDay: json['timeOfDay'] as String? ?? '',
      createdBy: json['createdBy'] as String? ?? 'clinician',
      isCompleted: json['isCompleted'] as bool? ?? false,
      isSkipped: json['isSkipped'] as bool? ?? false,
      skipReason: json['skipReason'] as String? ?? '',
    );
  }
}

class CareEvent {
  final String id;
  final String eventDate;
  final String eventType;
  final String eventKey;
  final String status;
  final int? value;
  final String severity;
  final List<String> symptoms;
  final String note;

  const CareEvent({
    this.id = '',
    required this.eventDate,
    required this.eventType,
    required this.eventKey,
    required this.status,
    this.value,
    this.severity = '',
    this.symptoms = const [],
    this.note = '',
  });

  bool get clinicianContactRecommended =>
      eventType == 'symptom' &&
      (severity == 'severe' ||
          symptoms.any(
            (item) => const {'pain', 'burning', 'sores'}.contains(item),
          ));

  factory CareEvent.fromJson(Map<String, dynamic> json) => CareEvent(
    id: json['id']?.toString() ?? '',
    eventDate: json['event_date']?.toString() ?? '',
    eventType: json['event_type']?.toString() ?? '',
    eventKey: json['event_key']?.toString() ?? '',
    status: json['status']?.toString() ?? '',
    value: (json['value'] as num?)?.toInt(),
    severity: json['severity']?.toString() ?? '',
    symptoms: (json['symptoms'] as List? ?? const [])
        .map((item) => item.toString())
        .toList(),
    note: json['note']?.toString() ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'event_date': eventDate,
    'event_type': eventType,
    'event_key': eventKey,
    'status': status,
    'value': value,
    'severity': severity,
    'symptoms': symptoms,
    'note': note,
  };
}

/// Represents a scheduled notification reminder.
class CareReminder {
  final String id;
  final String title;
  final String subtitle;
  final TimeOfDay time;
  final bool isEnabled;
  final String frequency;
  final String treatmentType;
  final List<int> repeatDays; // 1 = Monday, 7 = Sunday
  final bool isCompleted;
  final String notes;
  final DateTime? snoozedUntil;

  const CareReminder({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.time,
    this.isEnabled = true,
    this.frequency = 'Daily',
    this.treatmentType = 'Topical Serum',
    this.repeatDays = const [1, 2, 3, 4, 5, 6, 7],
    this.isCompleted = false,
    this.notes = '',
    this.snoozedUntil,
  });

  bool get isSnoozed {
    if (snoozedUntil == null) return false;
    return DateTime.now().isBefore(snoozedUntil!);
  }

  String get daysSummary {
    if (repeatDays.isEmpty || repeatDays.length == 7) {
      return 'Daily';
    }
    final sorted = List<int>.from(repeatDays)..sort();
    if (sorted.length == 5 &&
        sorted[0] == 1 &&
        sorted[1] == 2 &&
        sorted[2] == 3 &&
        sorted[3] == 4 &&
        sorted[4] == 5) {
      return 'Weekdays';
    }
    if (sorted.length == 2 && sorted[0] == 6 && sorted[1] == 7) {
      return 'Weekends';
    }

    const dayNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return sorted
        .map((d) => dayNames[d] ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  String get timeFormatted {
    final hour = time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$formattedHour:$minute $period';
  }

  CareReminder copyWith({
    String? id,
    String? title,
    String? subtitle,
    TimeOfDay? time,
    bool? isEnabled,
    String? frequency,
    String? treatmentType,
    List<int>? repeatDays,
    bool? isCompleted,
    String? notes,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
  }) {
    return CareReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      time: time ?? this.time,
      isEnabled: isEnabled ?? this.isEnabled,
      frequency: frequency ?? this.frequency,
      treatmentType: treatmentType ?? this.treatmentType,
      repeatDays: repeatDays ?? this.repeatDays,
      isCompleted: isCompleted ?? this.isCompleted,
      notes: notes ?? this.notes,
      snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'hour': time.hour,
      'minute': time.minute,
      'isEnabled': isEnabled,
      'frequency': frequency,
      'treatmentType': treatmentType,
      'repeatDays': repeatDays,
      'isCompleted': isCompleted,
      'notes': notes,
      'snoozedUntil': snoozedUntil?.toIso8601String(),
    };
  }

  factory CareReminder.fromJson(Map<String, dynamic> json) {
    return CareReminder(
      id:
          json['id'] as String? ??
          'rem_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      time: TimeOfDay(
        hour: json['hour'] as int? ?? 8,
        minute: json['minute'] as int? ?? 0,
      ),
      isEnabled: json['isEnabled'] as bool? ?? true,
      frequency: json['frequency'] as String? ?? 'Daily',
      treatmentType: json['treatmentType'] as String? ?? 'Topical Serum',
      repeatDays:
          (json['repeatDays'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [1, 2, 3, 4, 5, 6, 7],
      isCompleted: json['isCompleted'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      snoozedUntil: json['snoozedUntil'] != null
          ? DateTime.tryParse(json['snoozedUntil'] as String)
          : null,
    );
  }
}

/// Represents a meal inside the daily hair nutrition guide.
class DietMeal {
  final String type;
  final String name;
  final String nutrients;
  final String benefit;
  final bool isCompleted;

  const DietMeal({
    required this.type,
    required this.name,
    required this.nutrients,
    required this.benefit,
    this.isCompleted = false,
  });

  DietMeal copyWith({
    String? type,
    String? name,
    String? nutrients,
    String? benefit,
    bool? isCompleted,
  }) {
    return DietMeal(
      type: type ?? this.type,
      name: name ?? this.name,
      nutrients: nutrients ?? this.nutrients,
      benefit: benefit ?? this.benefit,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  factory DietMeal.fromJson(Map<String, dynamic> json) {
    return DietMeal(
      type: json['type'] as String? ?? 'Meal',
      name: json['name'] as String? ?? '',
      nutrients: json['nutrients'] as String? ?? '',
      benefit: json['benefit'] as String? ?? '',
      isCompleted:
          (json['isCompleted'] ?? json['is_completed']) as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type,
    'name': name,
    'nutrients': nutrients,
    'benefit': benefit,
    'isCompleted': isCompleted,
  };
}

class DietFoodSuggestion {
  final String id;
  final String name;
  final String frequency;
  final List<int> weekdays;
  final String startDate;
  final String assessmentReference;
  final bool active;
  final bool isCompleted;

  const DietFoodSuggestion({
    required this.id,
    required this.name,
    required this.frequency,
    this.weekdays = const [],
    required this.startDate,
    this.assessmentReference = '',
    this.active = true,
    this.isCompleted = false,
  });

  bool isDueOn(DateTime date) {
    if (!active) return false;
    final start = DateTime.tryParse(startDate);
    if (start == null ||
        DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).isBefore(DateTime.utc(start.year, start.month, start.day))) {
      return false;
    }
    switch (frequency) {
      case 'alternate_days':
        return DateTime.utc(date.year, date.month, date.day)
            .difference(DateTime.utc(start.year, start.month, start.day))
            .inDays
            .isEven;
      case 'weekly':
        return weekdays.contains(date.weekday);
      default:
        return true;
    }
  }

  DietFoodSuggestion copyWith({bool? isCompleted, bool? active}) =>
      DietFoodSuggestion(
        id: id,
        name: name,
        frequency: frequency,
        weekdays: weekdays,
        startDate: startDate,
        assessmentReference: assessmentReference,
        active: active ?? this.active,
        isCompleted: isCompleted ?? this.isCompleted,
      );

  factory DietFoodSuggestion.fromJson(Map<String, dynamic> json) =>
      DietFoodSuggestion(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        frequency: json['frequency']?.toString() ?? 'daily',
        weekdays: (json['weekdays'] as List? ?? const [])
            .whereType<num>()
            .map((v) => v.toInt())
            .where((v) => v >= 1 && v <= 7)
            .toList(),
        startDate:
            json['start_date']?.toString() ??
            DateTime.now().toIso8601String().substring(0, 10),
        assessmentReference: json['assessment_reference']?.toString() ?? '',
        active: json['active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'frequency': frequency,
    'weekdays': weekdays,
    'start_date': startDate,
    'assessment_reference': assessmentReference,
    'active': active,
    'source': 'assessment_ai',
  };
}

/// Represents an active product shipment with tracking timeline.
class CareOrder {
  final String orderId;
  final String orderDate;
  final String estimatedDelivery;
  final String status;
  final int currentStep;
  final String? shiprocketStatus;
  final String courierName;
  final String trackingNumber;
  final String shiprocketShipmentId;
  final String deliveryAddress;
  final List<String> items;
  final int totalAmount;
  final String? cancellationReason;
  final String? paymentStatus;
  final String? paymentGateway;
  final String? refundStatus;
  final double? refundAmount;
  final double? refundPendingAmount;
  final List<CareOrderRefund>? refunds;
  final List<CareOrderHistoryEvent>? history;

  const CareOrder({
    required this.orderId,
    required this.orderDate,
    required this.estimatedDelivery,
    required this.status,
    required this.currentStep,
    this.shiprocketStatus = '',
    required this.courierName,
    required this.trackingNumber,
    this.shiprocketShipmentId = '',
    required this.deliveryAddress,
    required this.items,
    required this.totalAmount,
    this.cancellationReason = '',
    this.paymentStatus = 'Pending',
    this.paymentGateway = '',
    this.refundStatus = '',
    this.refundAmount = 0,
    this.refundPendingAmount = 0,
    this.refunds = const [],
    this.history = const [],
  });

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'orderDate': orderDate,
    'estimatedDelivery': estimatedDelivery,
    'status': status,
    'currentStep': currentStep,
    'shiprocketStatus': shiprocketStatus ?? '',
    'courierName': courierName,
    'trackingNumber': trackingNumber,
    'shiprocketShipmentId': shiprocketShipmentId,
    'deliveryAddress': deliveryAddress,
    'items': items,
    'totalAmount': totalAmount,
    'cancellationReason': cancellationReason ?? '',
    'paymentStatus': paymentStatus ?? 'Pending',
    'paymentGateway': paymentGateway ?? '',
    'refundStatus': refundStatus ?? '',
    'refundAmount': refundAmount ?? 0,
    'refundPendingAmount': refundPendingAmount ?? 0,
    'refunds': (refunds ?? const []).map((refund) => refund.toJson()).toList(),
    'history': (history ?? const []).map((event) => event.toJson()).toList(),
  };

  factory CareOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    List<String> parsedItems = [];
    if (rawItems is List) {
      parsedItems = rawItems.map((it) {
        if (it is String) return it;
        if (it is Map) {
          final title = it['title'] ?? it['name'] ?? 'Product';
          final qty = it['quantity'] ?? 1;
          return '$title × $qty';
        }
        return it.toString();
      }).toList();
    }

    final pricing = json['pricing'] is Map ? json['pricing'] as Map : null;
    final payment = json['payment'] is Map ? json['payment'] as Map : null;
    final total = _orderNumber(
      pricing?['total'] ?? json['totalAmount'] ?? json['total'],
    );

    final fulfillment = json['fulfillment'] is Map
        ? json['fulfillment'] as Map
        : null;
    final statusStr = (fulfillment?['status'] ?? json['status'] ?? 'New')
        .toString();
    final rawRefunds = payment?['refunds'] ?? json['refunds'];
    final rawHistory = json['timeline'] ?? json['history'];

    int step = 0;
    if (statusStr == 'Preparing') {
      step = 1;
    } else if (statusStr == 'Shipped') {
      step = 2;
    } else if (statusStr == 'Delivered') {
      step = 3;
    }

    final addr = json['shipping_address'] ?? json['deliveryAddress'];
    String formattedAddr = '';
    if (addr is String) {
      formattedAddr = addr;
    } else if (addr is Map) {
      formattedAddr =
          addr['formattedAddress'] as String? ??
          '${addr['name'] ?? ''}, ${addr['house_number'] ?? ''}, ${addr['street'] ?? ''}, ${addr['city'] ?? ''}';
    }

    return CareOrder(
      orderId: json['order_id'] as String? ?? json['orderId'] as String? ?? '',
      orderDate:
          json['created_at'] as String? ?? json['orderDate'] as String? ?? '',
      estimatedDelivery:
          (fulfillment?['shiprocket_eta'] ?? json['estimatedDelivery'] ?? '')
              .toString(),
      status: statusStr,
      currentStep: (json['currentStep'] as num?)?.toInt() ?? step,
      shiprocketStatus:
          (fulfillment?['shiprocket_status'] ?? json['shiprocketStatus'] ?? '')
              .toString(),
      courierName: (fulfillment?['courier'] ?? json['courierName'] ?? '')
          .toString(),
      trackingNumber:
          (fulfillment?['tracking_number'] ?? json['trackingNumber'] ?? '')
              .toString(),
      shiprocketShipmentId:
          (fulfillment?['shiprocket_shipment_id'] ??
                  json['shiprocketShipmentId'] ??
                  '')
              .toString(),
      deliveryAddress: formattedAddr,
      items: parsedItems,
      totalAmount: total.toInt(),
      cancellationReason:
          (fulfillment?['cancellation_reason'] ??
                  json['cancellationReason'] ??
                  '')
              .toString(),
      paymentStatus:
          (payment?['payment_status'] ??
                  json['payment_status'] ??
                  json['paymentStatus'] ??
                  'Pending')
              .toString(),
      paymentGateway:
          (payment?['gateway'] ??
                  json['payment_gateway'] ??
                  json['paymentGateway'] ??
                  '')
              .toString(),
      refundStatus:
          (payment?['refund_status'] ??
                  json['refund_status'] ??
                  json['refundStatus'] ??
                  '')
              .toString(),
      refundAmount: _orderNumber(
        payment?['refund_amount'] ?? json['refundAmount'],
      ),
      refundPendingAmount: _orderNumber(
        payment?['refund_pending_amount'] ?? json['refundPendingAmount'],
      ),
      refunds: rawRefunds is List
          ? rawRefunds
                .whereType<Map>()
                .map(
                  (refund) => CareOrderRefund.fromJson(
                    Map<String, dynamic>.from(refund),
                  ),
                )
                .toList()
          : const [],
      history: rawHistory is List
          ? rawHistory
                .whereType<Map>()
                .map(
                  (event) => CareOrderHistoryEvent.fromJson(
                    Map<String, dynamic>.from(event),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

double _orderNumber(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

class CareOrderRefund {
  final String id;
  final double amount;
  final String status;
  final String currency;
  final String updatedAt;

  const CareOrderRefund({
    required this.id,
    required this.amount,
    required this.status,
    required this.currency,
    required this.updatedAt,
  });

  factory CareOrderRefund.fromJson(Map<String, dynamic> json) =>
      CareOrderRefund(
        id: (json['id'] ?? json['refund_id'] ?? '').toString(),
        amount: _orderNumber(json['amount']),
        status: (json['status'] ?? 'pending').toString(),
        currency: (json['currency'] ?? 'INR').toString(),
        updatedAt: (json['updated_at'] ?? json['updatedAt'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'status': status,
    'currency': currency,
    'updated_at': updatedAt,
  };
}

class CareOrderHistoryEvent {
  final String label;
  final String timestamp;
  final bool done;

  const CareOrderHistoryEvent({
    required this.label,
    required this.timestamp,
    this.done = true,
  });

  factory CareOrderHistoryEvent.fromJson(Map<String, dynamic> json) =>
      CareOrderHistoryEvent(
        label: (json['label'] ?? json['title'] ?? '').toString(),
        timestamp: (json['timestamp'] ?? json['created_at'] ?? '').toString(),
        done: json['done'] is bool ? json['done'] as bool : true,
      );

  Map<String, dynamic> toJson() => {
    'label': label,
    'timestamp': timestamp,
    'done': done,
  };
}

class CareTrackingEvent {
  final String date;
  final String status;
  final String activity;
  final String location;

  const CareTrackingEvent({
    required this.date,
    required this.status,
    required this.activity,
    required this.location,
  });

  factory CareTrackingEvent.fromJson(Map<String, dynamic> json) =>
      CareTrackingEvent(
        date: json['date']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        activity: json['activity']?.toString() ?? '',
        location: json['location']?.toString() ?? '',
      );
}

class CareOrderTracking {
  final String awbCode;
  final String courier;
  final String currentStatus;
  final String estimatedDelivery;
  final String origin;
  final String destination;
  final String trackUrl;
  final String updatedAt;
  final String? trackingMode;
  final bool? isStaleProviderFallback;
  final List<CareTrackingEvent> events;

  const CareOrderTracking({
    required this.awbCode,
    required this.courier,
    required this.currentStatus,
    required this.estimatedDelivery,
    required this.origin,
    required this.destination,
    required this.trackUrl,
    required this.updatedAt,
    this.trackingMode = '',
    this.isStaleProviderFallback = false,
    required this.events,
  });

  factory CareOrderTracking.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['events'];
    return CareOrderTracking(
      awbCode: json['awb_code']?.toString() ?? '',
      courier: json['courier']?.toString() ?? '',
      currentStatus: json['current_status']?.toString() ?? '',
      estimatedDelivery: json['estimated_delivery']?.toString() ?? '',
      origin: json['origin']?.toString() ?? '',
      destination: json['destination']?.toString() ?? '',
      trackUrl: json['track_url']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
      trackingMode: json['tracking_mode']?.toString() ?? '',
      isStaleProviderFallback: json['is_stale_provider_fallback'] == true,
      events: rawEvents is List
          ? rawEvents
                .whereType<Map>()
                .map(
                  (event) => CareTrackingEvent.fromJson(
                    Map<String, dynamic>.from(event),
                  ),
                )
                .toList()
          : const [],
    );
  }
}
