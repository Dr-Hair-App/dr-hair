import 'dart:io';
import 'dart:typed_data';

import 'package:dr_hair/core/media/data/smart_image_upload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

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

  test(
    'prepares images above the Cloudflare limit as validated WebP bytes',
    () async {
      final source = Uint8List(
        SmartImageUploadService.backendConversionLimitBytes + 1,
      );
      var compressorCalled = false;
      final prepared = await SmartImageUploadService(
        compressBytes: (_, maxDimension, quality) async {
          compressorCalled = true;
          expect(maxDimension, SmartImageUploadService.defaultMaxDimension);
          expect(quality, SmartImageUploadService.defaultQuality);
          return Uint8List.fromList([
            0x52,
            0x49,
            0x46,
            0x46,
            0,
            0,
            0,
            0,
            0x57,
            0x45,
            0x42,
            0x50,
          ]);
        },
      ).prepareBytes(source, filename: 'before.png');

      expect(compressorCalled, isTrue);
      expect(prepared.filename, 'before.webp');
      expect(prepared.optimized, isTrue);
      expect(prepared.optimizationStatus, 'client_webp_prepared');
      expect(prepared.originalBytes, source.length);
      expect(prepared.uploadBytes, 12);
    },
  );

  test(
    'losslessly encodes supported large inputs without changing pixels',
    () async {
      final sourceImage = img.Image(width: 2, height: 2);
      sourceImage.setPixelRgba(0, 0, 15, 80, 170, 255);
      sourceImage.setPixelRgba(1, 0, 240, 20, 60, 255);
      sourceImage.setPixelRgba(0, 1, 90, 190, 30, 255);
      sourceImage.setPixelRgba(1, 1, 40, 50, 60, 120);
      final png = img.encodePng(sourceImage);
      final source = Uint8List(
        SmartImageUploadService.backendConversionLimitBytes + 1,
      )..setRange(0, png.length, png);

      final prepared = await const SmartImageUploadService().prepareBytes(
        source,
        filename: 'large.png',
      );
      final decodedWebP = img.decodeImage(prepared.bytes)!;

      expect(prepared.optimizationStatus, 'client_webp_prepared');
      for (var y = 0; y < sourceImage.height; y++) {
        for (var x = 0; x < sourceImage.width; x++) {
          final expected = sourceImage.getPixel(x, y);
          final actual = decodedWebP.getPixel(x, y);
          expect(actual.r, expected.r);
          expect(actual.g, expected.g);
          expect(actual.b, expected.b);
        }
      }
    },
  );

  test('losslessly encodes native-decoded PNG pixels as WebP', () async {
    final rasterImage = img.Image(width: 1, height: 1);
    rasterImage.setPixelRgba(0, 0, 70, 120, 210, 255);
    final nativePng = img.encodePng(rasterImage);
    final prepared =
        await SmartImageUploadService(
          compressBytes: (_, _, _) async => nativePng,
        ).prepareBytes(
          Uint8List(SmartImageUploadService.backendConversionLimitBytes + 1),
          filename: 'phone.heic',
        );
    final webp = img.decodeImage(prepared.bytes)!;

    expect(prepared.filename, 'phone.webp');
    expect(webp.getPixel(0, 0).r, rasterImage.getPixel(0, 0).r);
    expect(webp.getPixel(0, 0).g, rasterImage.getPixel(0, 0).g);
    expect(webp.getPixel(0, 0).b, rasterImage.getPixel(0, 0).b);
  });

  test(
    'converts unsupported formats locally even below the backend limit',
    () async {
      final rasterImage = img.Image(width: 1, height: 1);
      rasterImage.setPixelRgb(0, 0, 70, 120, 210);
      final prepared = await SmartImageUploadService(
        compressBytes: (_, _, _) async => img.encodePng(rasterImage),
      ).prepareBytes(Uint8List.fromList([1, 2, 3]), filename: 'scan.tiff');

      expect(prepared.filename, 'scan.webp');
      expect(prepared.optimizationStatus, 'client_webp_prepared');
      expect(img.decodeImage(prepared.bytes)!.getPixel(0, 0).r, 70);
    },
  );

  test(
    'does not upload an unconverted file above the Cloudflare limit',
    () async {
      final source = File('${tempDirectory.path}/large.jpg');
      await source.writeAsBytes(
        Uint8List(SmartImageUploadService.backendConversionLimitBytes + 1),
      );
      final service = SmartImageUploadService(
        supportDirectoryProvider: () async => tempDirectory,
        compressFile: (_, _, _) async => null,
      );

      await expectLater(
        service.prepare(source.path),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        await Directory('${tempDirectory.path}/drhair_uploads').list().toList(),
        isEmpty,
      );
    },
  );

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
