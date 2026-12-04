import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Image upload preparation shared by profile, progress, and assessment APIs.
///
/// The source is kept locally. Files over Cloudflare Images' 20 MiB conversion
/// ceiling are prepared as WebP before upload; smaller images are transcoded by
/// the backend using its lossless WebP conversion path.
class PreparedUploadImage {
  const PreparedUploadImage({
    required this.originalPath,
    required this.uploadPath,
    required this.originalBytes,
    required this.uploadBytes,
    required this.optimized,
    required this.optimizationStatus,
  });

  final String originalPath;
  final String uploadPath;
  final int originalBytes;
  final int uploadBytes;
  final bool optimized;
  final String optimizationStatus;
}

class PreparedUploadBytes {
  const PreparedUploadBytes({
    required this.bytes,
    required this.filename,
    required this.originalBytes,
    required this.uploadBytes,
    required this.optimized,
    required this.optimizationStatus,
  });

  final Uint8List bytes;
  final String filename;
  final int originalBytes;
  final int uploadBytes;
  final bool optimized;
  final String optimizationStatus;
}

class SmartImageUploadService {
  const SmartImageUploadService({
    this.supportDirectoryProvider,
    this.compressFile,
    this.compressBytes,
  });

  @visibleForTesting
  final Future<Directory> Function()? supportDirectoryProvider;

  @visibleForTesting
  final Future<Uint8List?> Function(String path, int maxDimension, int quality)?
  compressFile;

  @visibleForTesting
  final Future<Uint8List?> Function(
    Uint8List bytes,
    int maxDimension,
    int quality,
  )?
  compressBytes;

  static const int maxFileBytes = 25 * 1024 * 1024;
  static const int backendConversionLimitBytes = 20 * 1024 * 1024;
  static const int maxSourceBytes = 100 * 1024 * 1024;
  static const int defaultMaxDimension = 20_000;
  static const int defaultQuality = 100;

  static String _extension(String path) {
    final basename = path.split(RegExp(r'[/\\]')).last;
    final dot = basename.lastIndexOf('.');
    return dot < 0 ? '' : basename.substring(dot);
  }

  static bool _requiresClientWebP(int byteCount, String filename) {
    if (byteCount > backendConversionLimitBytes) return true;
    final extension = _extension(filename).replaceFirst('.', '').toLowerCase();
    return !const {
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
      'heic',
    }.contains(extension);
  }

  static bool _isWebP(Uint8List bytes) =>
      bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50;

  static Uint8List? _encodeLosslessWebP(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    return img.encodeWebP(decoded, lossless: true);
  }

  Future<Uint8List> _convertFileToWebP(
    String path,
    int maxDimension,
    int quality,
  ) async {
    final sourceBytes = await File(path).readAsBytes();
    final lossless = await compute(_encodeLosslessWebP, sourceBytes);
    Uint8List? converted = lossless;
    if (converted == null) {
      final raster =
          await (compressFile?.call(path, maxDimension, quality) ??
              FlutterImageCompress.compressWithFile(
                path,
                format: CompressFormat.png,
                quality: quality,
                minWidth: maxDimension,
                minHeight: maxDimension,
              ));
      if (raster != null) {
        converted = _isWebP(raster)
            ? raster
            : await compute(_encodeLosslessWebP, raster);
      }
    }
    if (converted == null || !_isWebP(converted)) {
      throw const FileSystemException(
        'This image could not be prepared as WebP. It was not uploaded; choose another image.',
      );
    }
    if (converted.length > maxFileBytes) {
      throw const FileSystemException(
        'The WebP image exceeds the 25 MiB upload limit. Choose a smaller image.',
      );
    }
    return converted;
  }

  Future<Uint8List> _convertBytesToWebP(
    Uint8List bytes,
    int maxDimension,
    int quality,
  ) async {
    final lossless = await compute(_encodeLosslessWebP, bytes);
    Uint8List? converted = lossless;
    if (converted == null) {
      final raster =
          await (compressBytes?.call(bytes, maxDimension, quality) ??
              FlutterImageCompress.compressWithList(
                bytes,
                format: CompressFormat.png,
                quality: quality,
                minWidth: maxDimension,
                minHeight: maxDimension,
              ));
      if (raster != null) {
        converted = _isWebP(raster)
            ? raster
            : await compute(_encodeLosslessWebP, raster);
      }
    }
    if (converted == null || !_isWebP(converted)) {
      throw const FileSystemException(
        'This image could not be prepared as WebP. It was not uploaded; choose another image.',
      );
    }
    if (converted.length > maxFileBytes) {
      throw const FileSystemException(
        'The WebP image exceeds the 25 MiB upload limit. Choose a smaller image.',
      );
    }
    return converted;
  }

  Future<PreparedUploadImage> prepare(
    String sourcePath, {
    int maxDimension = defaultMaxDimension,
    int quality = defaultQuality,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const FileSystemException(
        'The selected image is no longer available.',
      );
    }
    final sourceBytes = await source.length();
    if (sourceBytes <= 0) {
      throw const FileSystemException('The selected image is empty.');
    }
    if (sourceBytes > maxSourceBytes) {
      throw const FileSystemException(
        'This image is larger than 100 MiB. Choose a smaller image.',
      );
    }

    if (sourceBytes > maxFileBytes) {
      throw const FileSystemException(
        'This image exceeds the 25 MiB upload limit. Choose a smaller image.',
      );
    }
    final support =
        await (supportDirectoryProvider?.call() ??
            getApplicationSupportDirectory());
    final uploadDirectory = Directory('${support.path}/drhair_uploads');
    await uploadDirectory.create(recursive: true);
    final sourceExtension = _extension(sourcePath);
    final extension = sourceExtension.isEmpty ? '.img' : sourceExtension;
    final stem = DateTime.now().microsecondsSinceEpoch.toString();
    final durablePath = '${uploadDirectory.path}/$stem.original$extension';
    await source.copy(durablePath);
    try {
      if (_requiresClientWebP(sourceBytes, sourcePath)) {
        final webp = await _convertFileToWebP(
          durablePath,
          maxDimension,
          quality,
        );
        final webpPath = '${uploadDirectory.path}/$stem.webp';
        await File(webpPath).writeAsBytes(webp, flush: true);
        return PreparedUploadImage(
          originalPath: durablePath,
          uploadPath: webpPath,
          originalBytes: sourceBytes,
          uploadBytes: webp.length,
          optimized: true,
          optimizationStatus: 'client_webp_prepared',
        );
      }
      return PreparedUploadImage(
        originalPath: durablePath,
        uploadPath: durablePath,
        originalBytes: sourceBytes,
        uploadBytes: sourceBytes,
        optimized: false,
        optimizationStatus: 'backend_processing_pending',
      );
    } catch (_) {
      final originalFile = File(durablePath);
      if (await originalFile.exists()) await originalFile.delete();
      final webpFile = File('${uploadDirectory.path}/$stem.webp');
      if (await webpFile.exists()) await webpFile.delete();
      rethrow;
    }
  }

  /// Shared byte-based entry point for profile and other in-memory uploads.
  Future<PreparedUploadBytes> prepareBytes(
    Uint8List sourceBytes, {
    required String filename,
    int maxDimension = defaultMaxDimension,
    int quality = defaultQuality,
  }) async {
    if (sourceBytes.isEmpty) {
      throw const FileSystemException('The selected image is empty.');
    }
    if (sourceBytes.length > maxSourceBytes) {
      throw const FileSystemException(
        'This image is larger than 100 MiB. Choose a smaller image.',
      );
    }
    if (sourceBytes.length > maxFileBytes) {
      throw const FileSystemException(
        'This image exceeds the 25 MiB upload limit. Choose a smaller image.',
      );
    }
    if (_requiresClientWebP(sourceBytes.length, filename)) {
      final webp = await _convertBytesToWebP(
        sourceBytes,
        maxDimension,
        quality,
      );
      final stem = filename.replaceFirst(RegExp(r'\.[^.]+$'), '');
      return PreparedUploadBytes(
        bytes: webp,
        filename: '$stem.webp',
        originalBytes: sourceBytes.length,
        uploadBytes: webp.length,
        optimized: true,
        optimizationStatus: 'client_webp_prepared',
      );
    }
    return PreparedUploadBytes(
      bytes: sourceBytes,
      filename: filename,
      originalBytes: sourceBytes.length,
      uploadBytes: sourceBytes.length,
      optimized: false,
      optimizationStatus: 'backend_processing_pending',
    );
  }

  Future<void> deletePrepared(String originalPath, String? uploadPath) async {
    for (final path in {originalPath, ?uploadPath}) {
      if (!path.contains('/drhair_uploads/')) continue;
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }
}
