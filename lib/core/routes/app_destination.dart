import 'route_names.dart';

/// The supported destinations for app content and notification actions.
/// Unknown targets resolve to a safe screen rather than an arbitrary URL.
class AppDestination {
  static final RegExp _safeProductId = RegExp(
    r'^[a-zA-Z0-9_-][a-zA-Z0-9._-]{0,127}$',
  );

  final String type;
  final String? screen;
  final String? entityId;

  const AppDestination.screen(String name)
    : type = 'screen',
      screen = name,
      entityId = null;

  const AppDestination.product(String id)
    : type = 'product',
      screen = null,
      entityId = id;

  const AppDestination.report(String id)
    : type = 'report',
      screen = null,
      entityId = id;

  factory AppDestination.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'] ?? json['destination_type'];
    final normalizedType = rawType?.toString().trim().toLowerCase();
    final reportId = json['report_id'] ?? json['reportId'];
    if ({
          'report',
          'clinical_report',
          'report_shared',
        }.contains(normalizedType) ||
        (reportId is String && reportId.trim().isNotEmpty)) {
      final id = reportId ?? json['entityId'] ?? json['entity_id'] ?? '';
      return AppDestination.report(id is String ? id : id.toString());
    }
    if (rawType == 'product') {
      final id =
          json['entityId'] ?? json['entity_id'] ?? json['productId'] ?? '';
      return AppDestination.product(id is String ? id : id.toString());
    }
    if (rawType == 'screen' || json.containsKey('screen')) {
      final screen = json['screen'] ?? json['target'] ?? '';
      return AppDestination.screen(
        screen is String ? screen : screen.toString(),
      );
    }
    return const AppDestination.screen('');
  }

  factory AppDestination.fromNotificationData(Map<String, dynamic> data) {
    return AppDestination.fromJson(data);
  }

  /// Parses the limited set of destinations offered by the home banner editor.
  /// Keep this narrower than notification routing so banners cannot send
  /// patients to unrelated account or inbox screens.
  static AppDestination? fromBannerRoute(String rawRoute) {
    final raw = rawRoute.trim();
    if (raw.split('/').any((segment) => segment == '.' || segment == '..')) {
      return null;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith('/')) {
      return null;
    }
    const bannerScreens = <String, String>{
      '/hair-test': 'hair_test',
      '/products': 'products',
      '/videos': 'videos',
      '/reviews': 'reviews',
      '/clinic-appointment': 'clinic_appointment',
      '/wallet': 'wallet',
      '/referrals': 'referrals',
      '/orders': 'orders',
    };
    final screen = bannerScreens[uri.path];
    if (screen != null) return AppDestination.screen(screen);
    if (uri.pathSegments case ['products', final id]
        when _safeProductId.hasMatch(id)) {
      return AppDestination.product(id);
    }
    return null;
  }

  String? get location {
    if (type == 'report') {
      final id = entityId?.trim() ?? '';
      if (id.isEmpty || !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id)) {
        return RouteNames.treatmentDetails;
      }
      return '${RouteNames.treatmentDetails}?report_id=${Uri.encodeQueryComponent(id)}';
    }
    if (type == 'product') {
      final id = entityId?.trim();
      if (id == null || !_safeProductId.hasMatch(id)) {
        return null;
      }
      return RouteNames.productPath(id);
    }
    final normalized = (screen ?? '').trim().toLowerCase().replaceAll('-', '_');
    return switch (normalized) {
      'home' || 'dashboard' || 'main' => RouteNames.mainShell,
      'hair_test' ||
      'hairtest' ||
      'test' ||
      'assessment' => RouteNames.hairTest,
      'product' ||
      'products' ||
      'shop' ||
      'store' ||
      'catalog' => RouteNames.products,
      'video' || 'videos' || 'reels' || 'stories' => RouteNames.videos,
      'review' || 'reviews' => RouteNames.reviews,
      'notification' ||
      'notifications' ||
      'inbox' ||
      'alerts' => RouteNames.notifications,
      'profile' || 'account' || 'care_plan' || 'careplan' => RouteNames.profile,
      'routine' => RouteNames.routine,
      'order' || 'orders' || 'my_orders' => RouteNames.orders,
      'wallet' => RouteNames.rewardsWallet,
      'referral' || 'referrals' || 'rewards' => RouteNames.referralRewards,
      'appointment' ||
      'appointments' ||
      'clinic_appointment' ||
      'consultation' => RouteNames.clinicAppointment,
      'cart' || 'bag' => RouteNames.cart,
      'report' ||
      'reports' ||
      'clinical_report' ||
      'clinical_reports' ||
      'clinical_record' ||
      'treatment_details' => RouteNames.treatmentDetails,
      'reminder' || 'reminders' => RouteNames.reminders,
      'diet' || 'diet_plan' || 'dietplan' => RouteNames.dietPlan,
      'privacy' || 'privacy_policy' => RouteNames.privacyPolicy,
      'terms' || 'terms_and_conditions' => RouteNames.terms,
      'assessment_result' => RouteNames.assessmentResult,
      _ => null,
    };
  }

  String get fallbackLocation => type == 'product'
      ? RouteNames.products
      : type == 'report'
      ? RouteNames.treatmentDetails
      : RouteNames.mainShell;

  static final Set<String> _knownStaticRoutes = {
    RouteNames.mainShell,
    RouteNames.splash,
    RouteNames.home,
    RouteNames.reviews,
    RouteNames.hairTest,
    RouteNames.videos,
    RouteNames.profile,
    RouteNames.settings,
    RouteNames.updateProfile,
    RouteNames.rewardsWallet,
    RouteNames.referralRewards,
    RouteNames.treatmentDetails,
    RouteNames.cart,
    RouteNames.notifications,
    RouteNames.productDetails,
    RouteNames.checkout,
    RouteNames.signin,
    RouteNames.otp,
    RouteNames.completeProfile,
    RouteNames.about,
    RouteNames.routine,
    RouteNames.progress,
    RouteNames.clinicAppointment,
    RouteNames.dietPlan,
    RouteNames.reminders,
    RouteNames.orders,
    RouteNames.orderTracking,
    RouteNames.policy,
    RouteNames.privacyPolicy,
    RouteNames.terms,
    RouteNames.returnsRefunds,
    RouteNames.cancellationPolicy,
    RouteNames.products,
    RouteNames.assessmentResult,
  };

  /// Validates whether a candidate URI path exists in the app's routing table.
  static bool isValidRoute(String? path) {
    if (path == null || path.trim().isEmpty) return false;
    final clean = path.trim();
    if (_knownStaticRoutes.contains(clean)) return true;
    final uri = Uri.tryParse(clean);
    if (uri?.path == RouteNames.treatmentDetails &&
        uri!.queryParameters.length == 1) {
      final reportId = uri.queryParameters['report_id'];
      return reportId != null &&
          RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(reportId);
    }
    if (uri?.pathSegments case ['products', final productId]) {
      return _safeProductId.hasMatch(productId);
    }
    return false;
  }

  /// Resolves a candidate destination into a guaranteed valid route.
  /// If the target route does not exist or is malformed, falls back safely to
  /// [fallback] rather than throwing or crashing GoRouter.
  static String resolveSafeLocation(
    String? candidateLocation, {
    String fallback = RouteNames.notifications,
  }) {
    if (isValidRoute(candidateLocation)) {
      return candidateLocation!;
    }
    return fallback;
  }
}
