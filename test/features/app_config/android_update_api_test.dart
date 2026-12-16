import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dr_hair/features/app_config/data/android_update_api.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.payload);
  final Map<String, dynamic> payload;
  RequestOptions? request;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  Map<String, dynamic> payload() => {
    'status': 'success',
    'data': {
      'status': 'optional',
      'release': {
        'id': 'release-3',
        'packageId': 'com.drhair',
        'versionName': '1.0.2',
        'versionCode': 3,
        'minSdk': 24,
        'sizeBytes': 100,
        'sha256': 'a' * 64,
        'signerSha256': 'b' * 64,
        'releaseNotes': 'Fixes',
      },
    },
  };

  test(
    'requests direct release for the installed build and parses valid metadata',
    () async {
      final adapter = _Adapter(payload());
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      final result = await AndroidUpdateApi(dio).check(build: 2, sdk: 24);
      expect(result.status, AndroidUpdateStatus.optional);
      expect(result.release?.id, 'release-3');
      expect(adapter.request?.queryParameters, {
        'channel': 'direct',
        'build': 2,
        'sdk': 24,
      });
      dio.close();
    },
  );

  test('rejects a mismatched package, signer hash or downgrade', () async {
    for (final change in [
      {'packageId': 'other.app'},
      {'signerSha256': 'bad'},
      {'versionCode': 2},
    ]) {
      final data = payload();
      ((data['data'] as Map)['release'] as Map).addAll(change);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = _Adapter(data);
      await expectLater(
        AndroidUpdateApi(dio).check(build: 2, sdk: 24),
        throwsFormatException,
      );
      dio.close();
    }
  });
}
