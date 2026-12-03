import 'dart:io';
import 'dart:typed_data';

import 'package:dr_hair/core/media/data/smart_image_upload_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDirectory;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('drhair-upload-');
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  test(
    'keeps original bytes when the image codec cannot optimize them',
    () async {
      final source = File('${tempDirectory.path}/source.jpg');
      final sourceBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3]);
      await source.writeAsBytes(sourceBytes);
      final service = SmartImageUploadService(
        supportDirectoryProvider: () async => tempDirectory,
      );

      final prepared = await service.prepare(source.path);

      expect(prepared.optimized, isFalse);
      expect(prepared.originalBytes, sourceBytes.length);
      expect(prepared.uploadBytes, sourceBytes.length);
      expect(prepared.optimizationStatus, 'backend_processing_pending');
      expect(prepared.uploadPath, prepared.originalPath);
      expect(await File(prepared.uploadPath).readAsBytes(), sourceBytes);
    },
  );

  test('sends original picked image bytes for backend processing', () async {
    final source = Uint8List.fromList([1, 2, 3, 4]);
    var compressorCalled = false;
    final prepared = await SmartImageUploadService(
      compressBytes: (bytes, maxDimension, quality) async {
        compressorCalled = true;
        return Uint8List.fromList([0xff, 0xd8]);
      },
    ).prepareBytes(source, filename: 'avatar.png');
    expect(compressorCalled, isFalse);
    expect(prepared.filename, 'avatar.png');
    expect(prepared.optimized, isFalse);
    expect(prepared.optimizationStatus, 'backend_processing_pending');
    expect(prepared.originalBytes, source.length);
    expect(prepared.uploadBytes, source.length);
    expect(prepared.bytes, source);
  });

  test('does not run client compression that could alter the source', () async {
    final source = Uint8List.fromList([1, 2, 3, 4]);
    final prepared = await SmartImageUploadService(
      compressBytes: (_, _, _) async => Uint8List.fromList([1, 2, 3, 4, 5]),
    ).prepareBytes(source, filename: 'avatar.png');

    expect(prepared.optimized, isFalse);
    expect(prepared.filename, 'avatar.png');
    expect(prepared.optimizationStatus, 'backend_processing_pending');
    expect(prepared.bytes, source);
  });

  test('rejects files above the backend per-file limit', () async {
    final source = File('${tempDirectory.path}/oversized.jpg');
    await source
        .open(mode: FileMode.write)
        .then(
          (handle) => handle
              .setPosition(SmartImageUploadService.maxFileBytes + 1)
              .then((_) => handle.close()),
        );
    await expectLater(
      const SmartImageUploadService(supportDirectoryProvider: null)
          .prepare(source.path),
      throwsA(isA<FileSystemException>()),
    );
  });
}
