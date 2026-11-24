import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/routes/app_destination.dart';

void main() {
  test('product destination resolves an ID based route', () {
    final destination = AppDestination.fromJson({
      'type': 'product',
      'entityId': 'follicle-booster-serum',
      'fallback': 'products',
    });
    expect(destination.location, '/products/follicle-booster-serum');
    expect(destination.fallbackLocation, '/products');

    final upperCaseDestination = AppDestination.fromJson({
      'type': 'product',
      'entityId': 'PRD-17412345',
    });
    expect(upperCaseDestination.location, '/products/PRD-17412345');

    final underscoreDestination = AppDestination.fromJson({
      'type': 'product',
      'entityId': 'prd_custom_101',
    });
    expect(underscoreDestination.location, '/products/prd_custom_101');

    final dottedDestination = AppDestination.fromJson({
      'type': 'product',
      'entityId': 'prd.custom.v2',
    });
    expect(dottedDestination.location, '/products/prd.custom.v2');
    expect(AppDestination.isValidRoute('/products/prd.custom.v2'), isTrue);
  });

  test('unknown and malformed destinations cannot create routes', () {
    expect(AppDestination.fromJson({'type': 'booking'}).location, isNull);
    expect(
      AppDestination.fromJson({'type': 'product', 'entityId': '../profile'})
          .location,
      isNull,
    );
    expect(AppDestination.isValidRoute('/products/../profile'), isFalse);
  });

  test('clinic appointment destination uses the single doctor screen', () {
    expect(
      AppDestination.fromJson({
        'type': 'screen',
        'screen': 'clinic_appointment',
      }).location,
      '/clinic-appointment',
    );
  });

  test('banner routes only allow relevant app screens and exact products', () {
    expect(
      AppDestination.fromBannerRoute('/hair-test')?.location,
      '/hair-test',
    );
    expect(AppDestination.fromBannerRoute('/products')?.location, '/products');
    expect(
      AppDestination.fromBannerRoute('/products/prd_custom.01')?.location,
      '/products/prd_custom.01',
    );
    expect(AppDestination.fromBannerRoute('/notifications'), isNull);
    expect(AppDestination.fromBannerRoute('/profile'), isNull);
    expect(AppDestination.fromBannerRoute('https://example.test'), isNull);
    expect(AppDestination.fromBannerRoute('/products/../profile'), isNull);
  });

  test(
    'report pushes open the clinical reports tab with the report selected',
    () {
      final destination = AppDestination.fromNotificationData({
        'destination_type': 'report',
        'report_id': 'rep-123',
      });

      expect(destination.type, 'report');
      expect(destination.entityId, 'rep-123');
      expect(destination.location, '/treatment-details?report_id=rep-123');
      expect(
        AppDestination.resolveSafeLocation(destination.location),
        '/treatment-details?report_id=rep-123',
      );
    },
  );

  test('report id overrides an obsolete assessment-result screen target', () {
    final destination = AppDestination.fromNotificationData({
      'destination_type': 'screen',
      'screen': 'assessment_result',
      'report_id': 'rep-456',
    });

    expect(destination.location, '/treatment-details?report_id=rep-456');
    expect(
      AppDestination.isValidRoute('/treatment-details?report_id=../profile'),
      isFalse,
    );
  });

  test('screen aliases resolve correctly to canonical routes', () {
    expect(
      AppDestination.fromJson({'screen': 'consultation'}).location,
      '/clinic-appointment',
    );
    expect(
      AppDestination.fromJson({'screen': 'appointments'}).location,
      '/clinic-appointment',
    );
    expect(AppDestination.fromJson({'screen': 'reels'}).location, '/videos');
    expect(
      AppDestination.fromJson({'screen': 'care_plan'}).location,
      '/profile',
    );
    expect(AppDestination.fromJson({'screen': 'routine'}).location, '/routine');
    expect(
      AppDestination.fromJson({'screen': 'assessment'}).location,
      '/hair-test',
    );
  });

  test('safe route resolver handles invalid and non-existent locations', () {
    expect(AppDestination.isValidRoute('/clinic-appointment'), isTrue);
    expect(AppDestination.isValidRoute('/products/follicle-booster'), isTrue);
    expect(AppDestination.isValidRoute('/invalid-route-123'), isFalse);
    expect(AppDestination.isValidRoute(''), isFalse);
    expect(AppDestination.isValidRoute(null), isFalse);

    // Resolves valid routes as-is
    expect(
      AppDestination.resolveSafeLocation('/clinic-appointment'),
      '/clinic-appointment',
    );
    expect(
      AppDestination.resolveSafeLocation('/products/serum-101'),
      '/products/serum-101',
    );

    // Resolves unknown or malformed routes to safe fallback
    expect(
      AppDestination.resolveSafeLocation('/unknown/screen/does_not_exist'),
      '/notifications',
    );
    expect(AppDestination.resolveSafeLocation(null), '/notifications');
    expect(AppDestination.resolveSafeLocation('', fallback: '/'), '/');
  });
}
