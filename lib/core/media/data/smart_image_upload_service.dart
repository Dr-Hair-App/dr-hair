import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

Future<Uint8List?> _encodeLosslessWebPFromFile(Object task) async {
  final (String path, int maxDimension) = task as (String, int);
  final bytes = await File(path).readAsBytes();
  return SmartImageUploadService._encodeLosslessWebP((bytes, maxDimension));
}

/// Image upload preparation shared by profile, progress, and assessment APIs.
///
/// The original is kept locally for previews and edits. Upload paths are
/// prepared as WebP on the device so backend conversion is not on the request
/// path; batches use a bounded worker pool to avoid memory spikes.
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
    this.compressWebpFile,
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

  @visibleForTesting
  final Future<Uint8List?> Function(String path, int maxDimension, int quality)?
  compressWebpFile;

  static const int maxFileBytes = 25 * 1024 * 1024;
  static const int maxSourceBytes = 100 * 1024 * 1024;
  static const int defaultMaxDimension = 2048;
  static const int defaultQuality = 95;
  static const int defaultParallelism = 2;
  static int _uploadPathSequence = 0;

  static String _nextUploadStem() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_uploadPathSequence++}';

  static String _extension(String path) {
    final basename = path.split(RegExp(r'[/\\]')).last;
    final dot = basename.lastIndexOf('.');
    return dot < 0 ? '' : basename.substring(dot);
  }

  static bool _isManagedUploadPath(String path) =>
      path.replaceAll('\\', '/').toLowerCase().contains('/drhair_uploads/');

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

  static Uint8List? _encodeLosslessWebP(Object task) {
    final (Uint8List bytes, int maxDimension) = task as (Uint8List, int);
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      return null;
    }
    if (decoded == null) return null;
    final longestSide = math.max(decoded.width, decoded.height);
    final image = longestSide > maxDimension
        ? img.copyResize(
            decoded,
            width: (decoded.width * maxDimension / longestSide).round(),
            height: (decoded.height * maxDimension / longestSide).round(),
          )
        : decoded;
    return img.encodeWebP(image, lossless: true);
  }

  Future<Uint8List> _convertFileToWebP(
    String path,
    int maxDimension,
    int quality,
    bool preferNativeWebP,
  ) async {
    if (preferNativeWebP) {
      Uint8List? nativeWebP;
      try {
        nativeWebP = await (compressWebpFile?.call(
              path,
              maxDimension,
              quality,
            ) ??
            FlutterImageCompress.compressWithFile(
              path,
              format: CompressFormat.webp,
              quality: quality,
              minWidth: maxDimension,
              minHeight: maxDimension,
            ));
      } catch (_) {
        // Fall back to the cross-platform encoder below when native WebP is
        // unavailable on the current device or cannot decode this image.
      }
      if (nativeWebP != null && _isWebP(nativeWebP)) {
        if (nativeWebP.length > maxFileBytes) {
          throw const FileSystemException(
            'The WebP image exceeds the 25 MiB upload limit. Choose a smaller image.',
          );
        }
        return nativeWebP;
      }
    }

    // Read, decode, resize, and encode off the UI isolate. Passing the file
    // path avoids copying a large camera image through the isolate message.
    Uint8List? converted = await compute(_encodeLosslessWebPFromFile, (
      path,
      maxDimension,
    ));
    if (converted == null) {
      try {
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
          converted = await compute(_encodeLosslessWebP, (
            raster,
            maxDimension,
          ));
        }
      } catch (_) {
        converted = null;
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
    Uint8List? converted = await compute(_encodeLosslessWebP, (
      bytes,
      maxDimension,
    ));
    if (converted == null) {
      try {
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
          converted = await compute(_encodeLosslessWebP, (
            raster,
            maxDimension,
          ));
        }
      } catch (_) {
        converted = null;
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
    bool preferNativeWebP = false,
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
    final sourceExtension = _extension(sourcePath).toLowerCase();
    if (_isManagedUploadPath(sourcePath) && sourceExtension == '.webp') {
      final handle = await source.open();
      late final Uint8List signature;
      try {
        signature = await handle.read(12);
      } finally {
        await handle.close();
      }
      if (_isWebP(signature)) {
        return PreparedUploadImage(
          originalPath: sourcePath,
          uploadPath: sourcePath,
          originalBytes: sourceBytes,
          uploadBytes: sourceBytes,
          optimized: false,
          optimizationStatus: 'webp_ready',
        );
      }
    }
    final support =
        await (supportDirectoryProvider?.call() ??
            getApplicationSupportDirectory());
    final uploadDirectory = Directory('${support.path}/drhair_uploads');
    await uploadDirectory.create(recursive: true);
    final extension = sourceExtension.isEmpty ? '.img' : sourceExtension;
    final stem = _nextUploadStem();
    final durablePath = '${uploadDirectory.path}/$stem.original$extension';
    await source.copy(durablePath);
    try {
      final signature = await File(durablePath).open().then((file) async {
        try {
          return await file.read(12);
        } finally {
          await file.close();
        }
      });
      if (_isWebP(signature)) {
        final uploadPath = sourceExtension == '.webp'
            ? durablePath
            : '${uploadDirectory.path}/$stem.webp';
        if (uploadPath != durablePath) {
          await File(uploadPath)
              .writeAsBytes(await File(durablePath).readAsBytes(), flush: true);
        }
        return PreparedUploadImage(
          originalPath: durablePath,
          uploadPath: uploadPath,
          originalBytes: sourceBytes,
          uploadBytes: sourceBytes,
          optimized: sourceExtension != '.webp',
          optimizationStatus: sourceExtension == '.webp'
              ? 'webp_ready'
              : 'client_webp_prepared',
        );
      }
      final webp = await _convertFileToWebP(
        durablePath,
        maxDimension,
        quality,
        preferNativeWebP,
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
    } catch (_) {
      final originalFile = File(durablePath);
      if (await originalFile.exists()) await originalFile.delete();
      final webpFile = File('${uploadDirectory.path}/$stem.webp');
      if (await webpFile.exists()) await webpFile.delete();
      rethrow;
    }
  }

  /// Converts several local images on-device with a bounded worker pool.
  /// Results keep the input order; any partial local outputs are removed on failure.
  Future<List<PreparedUploadImage>> prepareMany(
    Iterable<String> sourcePaths, {
    int maxDimension = defaultMaxDimension,
    int quality = defaultQuality,
    int parallelism = defaultParallelism,
  }) async {
    final paths = sourcePaths.toList(growable: false);
    if (paths.isEmpty) return const [];
    if (parallelism < 1 || parallelism > 4) {
      throw ArgumentError.value(
        parallelism,
        'parallelism',
        'Must be between 1 and 4.',
      );
    }
    final results = List<PreparedUploadImage?>.filled(paths.length, null);
    final workerCount = math.min(parallelism, paths.length);
    var nextIndex = 0;
    Object? firstError;
    StackTrace? firstStack;

    Future<void> runWorker() async {
      while (firstError == null) {
        final index = nextIndex++;
        if (index >= paths.length) return;
        try {
          results[index] = await prepare(
            paths[index],
            maxDimension: maxDimension,
            quality: quality,
          );
        } catch (error, stack) {
          firstError ??= error;
          firstStack ??= stack;
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => runWorker()));
    if (firstError != null) {
      await Future.wait(
        results.whereType<PreparedUploadImage>().map(
          (image) => deletePrepared(image.originalPath, image.uploadPath),
        ),
      );
      Error.throwWithStackTrace(firstError!, firstStack!);
    }
    return results.cast<PreparedUploadImage>();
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
    if (_isWebP(sourceBytes)) {
      final stem = filename.replaceFirst(RegExp(r'\.[^.]+$'), '');
      return PreparedUploadBytes(
        bytes: sourceBytes,
        filename: '$stem.webp',
        originalBytes: sourceBytes.length,
        uploadBytes: sourceBytes.length,
        optimized: false,
        optimizationStatus: 'webp_ready',
      );
    }
    final webp = await _convertBytesToWebP(sourceBytes, maxDimension, quality);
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

  Future<void> deletePrepared(String originalPath, String? uploadPath) async {
    for (final path in {originalPath, ?uploadPath}) {
      if (!path.contains('/drhair_uploads/')) continue;
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }
}
