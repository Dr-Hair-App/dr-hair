import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dr_hair/core/network/dio_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _CaptureAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{}',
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
  TestWidgetsFlutterBinding.ensureInitialized();
  test('patient token is attached only to the configured API origin', () async {
    FlutterSecureStorage.setMockInitialValues({
      'dr_hair_session_token_v1': 'test-token',
    });
    final adapter = _CaptureAdapter();
    DioClient.mockAdapter = adapter;
    addTearDown(() => DioClient.mockAdapter = null);
    final client = DioClient(
      baseUrl: 'https://api.example.test',
      enableDebugLogging: false,
    );
    await client.dio.get('/orders');
    await client.dio.get('https://other.example.test/file');
    expect(
      adapter.requests.first.headers['Authorization'],
      'Bearer test-token',
    );
    expect(adapter.requests.last.headers.containsKey('Authorization'), isFalse);
  });
}
