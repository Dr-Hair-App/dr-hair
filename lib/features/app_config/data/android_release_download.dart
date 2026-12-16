import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// Downloads only a release returned by the first-party update service.
class AndroidReleaseDownload {
  AndroidReleaseDownload(this._dio);

  final Dio _dio;

  Future<File> download({
    required String releaseId,
    required int sizeBytes,
    required String sha256Hex,
    required Directory directory,
    CancelToken? cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(releaseId) ||
        sizeBytes <= 0 ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256Hex)) {
      throw const FormatException('Invalid app release metadata.');
    }
    final partial = File('${directory.path}/drhair-$releaseId.apk.part');
    final verified = File('${directory.path}/drhair-$releaseId.apk');
    if (await partial.exists()) await partial.delete();
    if (await verified.exists()) await verified.delete();
    try {
      await directory.create(recursive: true);
      final response = await _dio.get<ResponseBody>(
        '/api/v1/app/downloads/android/$releaseId/apk',
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: false,
          headers: {'Accept': 'application/vnd.android.package-archive'},
        ),
      );
      if (response.statusCode != 200 || response.data == null) {
        throw const FormatException('App download is unavailable.');
      }
      final sink = partial.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.data!.stream) {
          if (cancelToken?.isCancelled == true) {
            throw StateError('Download cancelled.');
          }
          received += chunk.length;
          if (received > sizeBytes) {
            throw const FormatException('App download size does not match.');
          }
          sink.add(chunk);
          onProgress?.call(received, sizeBytes);
        }
      } finally {
        await sink.close();
      }
      if (received != sizeBytes) {
        throw const FormatException('App download is incomplete.');
      }
      final digest = await sha256.bind(partial.openRead()).first;
      if (digest.toString() != sha256Hex.toLowerCase()) {
        throw const FormatException('App download integrity check failed.');
      }
      return await partial.rename(verified.path);
    } catch (_) {
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
  }
}
