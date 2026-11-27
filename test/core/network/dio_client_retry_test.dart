import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/network/dio_client.dart';

class _TransientAdapter implements HttpClientAdapter {
  int getCalls = 0;
  int postCalls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') {
      getCalls += 1;
      if (getCalls == 1) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'ok': true}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    postCalls += 1;
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionTimeout,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('DioClient retries idempotent GET once on transient error and never retries POST', () async {
    final adapter = _TransientAdapter();
    DioClient.mockAdapter = adapter;
    addTearDown(() => DioClient.mockAdapter = null);

    final client = DioClient(
      baseUrl: 'https://example.test',
      enableDebugLogging: false,
    );

    final getResponse = await client.dio.get<Map<String, dynamic>>('/ping');
    expect(getResponse.data?['ok'], true);
    expect(adapter.getCalls, 2);

    await expectLater(
      client.dio.post<Map<String, dynamic>>('/submit'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.postCalls, 1);
  });
}
