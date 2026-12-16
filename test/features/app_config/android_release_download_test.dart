import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dr_hair/features/app_config/data/android_release_download.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.bytes);
  final List<int> bytes;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody(Stream.value(Uint8List.fromList(bytes)), 200);
  }
}

void main() {
  late Directory directory;
  late Dio dio;
  final bytes = utf8.encode('sample apk');
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('drhair-update-test');
    dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = _Adapter(bytes);
  });
  tearDown(() async {
    dio.close(force: true);
    await directory.delete(recursive: true);
  });

  test('saves the APK only after size and hash match', () async {
    final file = await AndroidReleaseDownload(dio).download(
      releaseId: 'release-3',
      sizeBytes: bytes.length,
      sha256Hex: sha256.convert(bytes).toString(),
      directory: directory,
    );
    expect(await file.readAsBytes(), bytes);
    expect(file.path, endsWith('.apk'));
  });

  test('removes partial data if the hash is wrong', () async {
    await expectLater(
      AndroidReleaseDownload(dio).download(
        releaseId: 'release-3',
        sizeBytes: bytes.length,
        sha256Hex: '0' * 64,
        directory: directory,
      ),
      throwsFormatException,
    );
    expect(await directory.list().toList(), isEmpty);
  });

  test(
    'rejects a release identifier that could escape the download directory',
    () async {
      await expectLater(
        AndroidReleaseDownload(dio).download(
          releaseId: '../invalid',
          sizeBytes: bytes.length,
          sha256Hex: sha256.convert(bytes).toString(),
          directory: directory,
        ),
        throwsFormatException,
      );
    },
  );
}
