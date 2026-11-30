import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/location/user_location_service.dart';
import 'package:dr_hair/core/network/dio_client.dart';
import 'package:dr_hair/features/app_config/presentation/viewmodels/app_config_state.dart';

class _HeaderCaptureAdapter implements HttpClientAdapter {
  Map<String, dynamic> lastHeaders = const {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastHeaders = Map<String, dynamic>.from(options.headers);
    return ResponseBody.fromString(
      jsonEncode({'ok': true}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('DioClient attaches X-User-City and X-User-State from UserLocationService', () async {
    final adapter = _HeaderCaptureAdapter();
    DioClient.mockAdapter = adapter;
    UserLocationService.instance.setLocationForTest(city: 'Jaipur', state: 'Rajasthan');
    addTearDown(() {
      DioClient.mockAdapter = null;
      UserLocationService.instance.setLocationForTest(city: '', state: '');
    });

    final client = DioClient(baseUrl: 'https://example.test', enableDebugLogging: false);
    await client.dio.get<Map<String, dynamic>>('/api/v1/app/config');

    expect(adapter.lastHeaders['X-User-City'], 'Jaipur');
    expect(adapter.lastHeaders['X-User-State'], 'Rajasthan');
  });

  test('FeatureLocationRule parses out-of-area travel opt-in metadata', () {
    final rule = FeatureLocationRule.fromJson({
      'enabled': true,
      'effective_enabled': true,
      'location_matched': false,
      'allowed_cities': ['Jaipur'],
      'service_location': 'Jaipur Clinic',
      'allow_travel_opt_in': true,
    });

    expect(rule.enabled, true);
    expect(rule.locationMatched, false);
    expect(rule.allowedCities, ['Jaipur']);
    expect(rule.serviceLocation, 'Jaipur Clinic');
    expect(rule.allowTravelOptIn, true);
  });
}
