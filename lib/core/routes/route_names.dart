class RouteNames {
  RouteNames._();

  static const String mainShell = '/';
  static const String splash = '/splash';
  static const String home = '/home';
  static const String reviews = '/reviews';
  static const String hairTest = '/hair-test';
  static const String videos = '/videos';
  static const String profile = '/profile';
  static const String settings = '/settings';
  static const String updateProfile = '/update-profile';
  static const String rewardsWallet = '/wallet';
  static const String referralRewards = '/referrals';
  static const String treatmentDetails = '/treatment-details';
  static const String cart = '/cart';
  static const String notifications = '/notifications';
  static const String productDetails = '/product-details';
  static const String productById = '/products/:productId';
  static String productPath(String productId) =>
      '/products/${Uri.encodeComponent(productId)}';
  static const String checkout = '/checkout';
  static const String signin = '/signin';
  static const String otp = '/otp';
  static const String completeProfile = '/complete-profile';
  static const String about = '/about';
  static const String routine = '/routine';
  static const String progress = '/progress';
  static const String clinicAppointment = '/clinic-appointment';
  static const String dietPlan = '/diet-plan';
  static const String reminders = '/reminders';
  static const String orders = '/orders';
  static const String orderTracking = '/order-tracking';
  static const String policy = '/policy';
  static const String privacyPolicy = '/privacy-policy';
  static const String terms = '/terms';
  static const String returnsRefunds = '/returns-refunds';
  static const String cancellationPolicy = '/cancellation-policy';
  static const String products = '/products';
  static const String assessmentResult = '/assessment-result';
  static const String hairTestAssessment = '/hair-test/assessment/:refNo';
  static const String universalAssessment = '/assessment/:refNo';
  static String hairTestAssessmentPath(String refNo) =>
      '/hair-test/assessment/${Uri.encodeComponent(refNo.trim())}';
  static String universalAssessmentPath(String refNo) =>
      '/assessment/${Uri.encodeComponent(refNo.trim())}';
  static const String noInternet = '/no-internet';
}
