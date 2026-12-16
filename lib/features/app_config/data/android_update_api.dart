import 'package:dio/dio.dart';

enum AndroidUpdateStatus { none, optional, required, unsupported }

class AndroidUpdateRelease {
  const AndroidUpdateRelease({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.sizeBytes,
    required this.sha256,
    required this.signerSha256,
    required this.releaseNotes,
  });

  final String id;
  final String versionName;
  final int versionCode;
  final int minSdk;
  final int sizeBytes;
  final String sha256;
  final String signerSha256;
  final String releaseNotes;
}

class AndroidUpdateCheck {
  const AndroidUpdateCheck({required this.status, this.release});
  final AndroidUpdateStatus status;
  final AndroidUpdateRelease? release;
}

class AndroidUpdateApi {
  AndroidUpdateApi(this._dio);
  final Dio _dio;

  Future<AndroidUpdateCheck> check({
    required int build,
    required int sdk,
  }) async {
    if (build < 0 || sdk < 1) {
      throw const FormatException('Invalid Android version.');
    }
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/app/updates',
      queryParameters: {'channel': 'direct', 'build': build, 'sdk': sdk},
      options: Options(extra: {'silent': true}, followRedirects: false),
    );
    final body = response.data;
    if (body?['status'] != 'success' || body?['data'] is! Map) {
      throw const FormatException('Invalid update response.');
    }
    final data = Map<String, dynamic>.from(body!['data'] as Map);
    final status = switch (data['status']) {
      'none' => AndroidUpdateStatus.none,
      'optional' => AndroidUpdateStatus.optional,
      'required' => AndroidUpdateStatus.required,
      'unsupported' => AndroidUpdateStatus.unsupported,
      _ => throw const FormatException('Invalid update status.'),
    };
    if (status == AndroidUpdateStatus.none) {
      if (data['release'] != null) {
        throw const FormatException('Invalid update response.');
      }
      return const AndroidUpdateCheck(status: AndroidUpdateStatus.none);
    }
    if (data['release'] is! Map) {
      throw const FormatException('Missing release metadata.');
    }
    final release = Map<String, dynamic>.from(data['release'] as Map);
    final id = release['id'];
    final name = release['versionName'];
    final code = release['versionCode'];
    final minSdk = release['minSdk'];
    final size = release['sizeBytes'];
    final hash = release['sha256'];
    final signer = release['signerSha256'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
        release['packageId'] != 'com.drhair' ||
        name is! String ||
        !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(name) ||
        code is! int ||
        code <= build ||
        minSdk is! int ||
        minSdk < 1 ||
        size is! int ||
        size <= 0 ||
        hash is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(hash) ||
        signer is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(signer) ||
        (status == AndroidUpdateStatus.unsupported
            ? sdk >= minSdk
            : sdk < minSdk)) {
      throw const FormatException('Invalid app release metadata.');
    }
    return AndroidUpdateCheck(
      status: status,
      release: AndroidUpdateRelease(
        id: id,
        versionName: name,
        versionCode: code,
        minSdk: minSdk,
        sizeBytes: size,
        sha256: hash.toLowerCase(),
        signerSha256: signer.toLowerCase(),
        releaseNotes: release['releaseNotes'] is String
            ? release['releaseNotes'] as String
            : '',
      ),
    );
  }
}
