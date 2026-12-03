import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Image upload preparation shared by profile, progress, and assessment APIs.
///
/// The source is retained byte-for-byte and sent to the backend, which owns
/// storage and derivative generation. Client-side lossy re-encoding is avoided
/// so the stored source never loses image quality.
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
  static const int maxSourceBytes = 100 * 1024 * 1024;
  static const int defaultMaxDimension = 3072;
  static const int defaultQuality = 92;

  static String _extension(String path) {
    final basename = path.split(RegExp(r'[/\\]')).last;
    final dot = basename.lastIndexOf('.');
    return dot < 0 ? '' : basename.substring(dot);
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
        await (supportDirectoryProvider?.call() ?? getApplicationSupportDirectory());
    final uploadDirectory = Directory('${support.path}/drhair_uploads');
    await uploadDirectory.create(recursive: true);
    final sourceExtension = _extension(sourcePath);
    final extension = sourceExtension.isEmpty ? '.img' : sourceExtension;
    final stem = DateTime.now().microsecondsSinceEpoch.toString();
    final durablePath = '${uploadDirectory.path}/$stem.original$extension';
    await source.copy(durablePath);
    return PreparedUploadImage(
      originalPath: durablePath,
      uploadPath: durablePath,
      originalBytes: sourceBytes,
      uploadBytes: sourceBytes,
      optimized: false,
      optimizationStatus: 'backend_processing_pending',
    );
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
