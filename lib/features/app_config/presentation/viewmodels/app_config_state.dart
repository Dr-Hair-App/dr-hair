import 'package:equatable/equatable.dart';

class AppointmentBillingConfig extends Equatable {
  final bool configured;
  final bool payAtClinicEnabled;
  final bool onlinePayEnabled;
  final bool paymentRequired;
  final int? consultationFee;
  final String currency;
  final bool firstAppointmentFree;
  final bool isFirstAppointment;
  final int? effectiveFee;
  final bool? effectivePaymentRequired;

  const AppointmentBillingConfig({
    this.configured = true,
    this.payAtClinicEnabled = true,
    this.onlinePayEnabled = true,
    this.paymentRequired = false,
    this.consultationFee = 500,
    this.currency = 'INR',
    this.firstAppointmentFree = false,
    this.isFirstAppointment = false,
    this.effectiveFee,
    this.effectivePaymentRequired,
  });

  factory AppointmentBillingConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AppointmentBillingConfig();
    final rawFee = (json['consultation_fee'] as num?)?.toInt();
    final fee = rawFee ?? 500;
    final configured = json['configured'] != false;
    final payAtClinic = json['pay_at_clinic_enabled'] != null
        ? json['pay_at_clinic_enabled'] == true
        : (json['payment_required'] == true ? false : true);
    final onlinePay = json['online_pay_enabled'] != null
        ? json['online_pay_enabled'] == true
        : (json['payment_required'] == true ? true : true);
    return AppointmentBillingConfig(
      configured: configured,
      payAtClinicEnabled: payAtClinic || !onlinePay,
      onlinePayEnabled: onlinePay,
      paymentRequired: json['payment_required'] == true || (onlinePay && !payAtClinic),
      consultationFee: fee,
      currency: (json['currency'] as String?) ?? 'INR',
      firstAppointmentFree: json['first_appointment_free'] == true,
      isFirstAppointment: json['is_first_appointment'] == true,
      effectiveFee: (json['effective_fee'] as num?)?.toInt() ?? (json['first_appointment_free'] == true ? 0 : fee),
      effectivePaymentRequired: json['effective_payment_required'] as bool?,
    );
  }

  Map<String, dynamic> toJson() => {
    'configured': configured,
    'pay_at_clinic_enabled': payAtClinicEnabled,
    'online_pay_enabled': onlinePayEnabled,
    'payment_required': paymentRequired,
    'consultation_fee': consultationFee,
    'currency': currency,
    'first_appointment_free': firstAppointmentFree,
    'is_first_appointment': isFirstAppointment,
    if (effectiveFee != null) 'effective_fee': effectiveFee,
    if (effectivePaymentRequired != null)
      'effective_payment_required': effectivePaymentRequired,
  };

  @override
  List<Object?> get props => [
    configured,
    payAtClinicEnabled,
    onlinePayEnabled,
    paymentRequired,
    consultationFee,
    currency,
    firstAppointmentFree,
    isFirstAppointment,
    effectiveFee,
    effectivePaymentRequired,
  ];
}

class AppVersionCheck extends Equatable {
  final bool updateRequired;
  final bool updateAvailable;
  final bool maintenanceMode;
  final String? maintenanceMessage;
  final String? latestVersion;
  final String? minVersion;
  final String? downloadUrl;
  final String? releaseNotes;
  final String? updateMessage;

  const AppVersionCheck({
    this.updateRequired = false,
    this.updateAvailable = false,
    this.maintenanceMode = false,
    this.maintenanceMessage,
    this.latestVersion,
    this.minVersion,
    this.downloadUrl,
    this.releaseNotes,
    this.updateMessage,
  });

  factory AppVersionCheck.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AppVersionCheck();
    return AppVersionCheck(
      updateRequired: json['updateRequired'] == true,
      updateAvailable: json['updateAvailable'] == true,
      maintenanceMode: json['maintenanceMode'] == true,
      maintenanceMessage: json['maintenanceMessage']?.toString(),
      latestVersion: json['latestVersion']?.toString(),
      minVersion: json['minVersion']?.toString(),
      downloadUrl: json['downloadUrl']?.toString(),
      releaseNotes: json['releaseNotes']?.toString(),
      updateMessage: json['updateMessage']?.toString(),
    );
  }

  @override
  List<Object?> get props => [updateRequired, updateAvailable, maintenanceMode, maintenanceMessage, latestVersion, minVersion, downloadUrl, releaseNotes, updateMessage];
}

class FeatureLocationRule extends Equatable {
  final bool enabled;
  final bool effectiveEnabled;
  final bool locationMatched;
  final List<String> allowedCities;
  final String serviceLocation;
  final bool allowTravelOptIn;

  const FeatureLocationRule({
    this.enabled = true,
    this.effectiveEnabled = true,
    this.locationMatched = true,
    this.allowedCities = const [],
    this.serviceLocation = '',
    this.allowTravelOptIn = false,
  });

  factory FeatureLocationRule.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const FeatureLocationRule();
    final rawCities = json['allowed_cities'];
    final cities = rawCities is List
        ? rawCities.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return FeatureLocationRule(
      enabled: json['enabled'] != false,
      effectiveEnabled: json['effective_enabled'] != false,
      locationMatched: json['location_matched'] != false,
      allowedCities: cities,
      serviceLocation: json['service_location']?.toString().trim() ?? '',
      allowTravelOptIn: json['allow_travel_opt_in'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'effective_enabled': effectiveEnabled,
    'location_matched': locationMatched,
    'allowed_cities': allowedCities,
    'service_location': serviceLocation,
    'allow_travel_opt_in': allowTravelOptIn,
  };

  @override
  List<Object?> get props => [
    enabled,
    effectiveEnabled,
    locationMatched,
    allowedCities,
    serviceLocation,
    allowTravelOptIn,
  ];
}

/// State containing live feature flag availability for the Dr. Hair app.
class AppConfigState extends Equatable {
  final Map<String, bool> features;
  final Map<String, FeatureLocationRule> featureDetails;
  final AppointmentBillingConfig appointmentBilling;
  final AppVersionCheck versionCheck;
  final bool isLoading;
  final String? error;

  const AppConfigState({
    this.features = const <String, bool>{
      'shop': true,
      'clinic_appointment': true,
      'assessment': true,
      'videos': true,
      'reviews': true,
      'routine': true,
      'reminders': true,
      'reports': true,
    },
    this.featureDetails = const <String, FeatureLocationRule>{},
    this.appointmentBilling = const AppointmentBillingConfig(),
    this.versionCheck = const AppVersionCheck(),
    this.isLoading = false,
    this.error,
  });

  /// Check whether a specific feature flag is currently active.
  /// Falls back to [defaultValue] (defaults to true) if the flag is missing.
  bool isFeatureEnabled(String key, {bool defaultValue = true}) {
    return features[key] ?? defaultValue;
  }

  FeatureLocationRule? locationRuleFor(String key) => featureDetails[key];

  AppConfigState copyWith({
    Map<String, bool>? features,
    Map<String, FeatureLocationRule>? featureDetails,
    AppointmentBillingConfig? appointmentBilling,
    AppVersionCheck? versionCheck,
    bool? isLoading,
    String? error,
  }) {
    return AppConfigState(
      features: features ?? this.features,
      featureDetails: featureDetails ?? this.featureDetails,
      appointmentBilling: appointmentBilling ?? this.appointmentBilling,
      versionCheck: versionCheck ?? this.versionCheck,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  @override
  List<Object?> get props => [features, featureDetails, appointmentBilling, versionCheck, isLoading, error];
}
