import 'dart:async';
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
    'does not upload a non-WebP image when client conversion is unavailable',
    () async {
      final source = File('${tempDirectory.path}/source.jpg');
      final sourceBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3]);
      await source.writeAsBytes(sourceBytes);
      final service = SmartImageUploadService(
        supportDirectoryProvider: () async => tempDirectory,
      );

      await expectLater(
        service.prepare(source.path),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  test('converts assessment source to WebP before AI verification', () async {
    final source = File('${tempDirectory.path}/scalp.jpg');
    final image = img.Image(width: 2, height: 2);
    image.setPixelRgb(0, 0, 15, 80, 170);
    await source.writeAsBytes(img.encodeJpg(image));
    final prepared = await SmartImageUploadService(
      supportDirectoryProvider: () async => tempDirectory,
    ).prepare(source.path, maxDimension: 2048, quality: 88);

    expect(prepared.uploadPath, endsWith('.webp'));
    expect(prepared.optimizationStatus, 'client_webp_prepared');
    expect(
      img.decodeImage(await File(prepared.uploadPath).readAsBytes()),
      isNotNull,
    );
  });

  test('uses native WebP compression when fast conversion is requested', () async {
    final source = File('${tempDirectory.path}/native-scalp.jpg');
    final sourceImage = img.Image(width: 16, height: 16);
    sourceImage.setPixelRgb(0, 0, 15, 80, 170);
    await source.writeAsBytes(img.encodeJpg(sourceImage));
    final expected = Uint8List.fromList(
      img.encodeWebP(sourceImage, lossless: false, quality: 92),
    );
    var nativeCalled = false;
    String? nativeInputPath;
    var nativeMaxDimension = 0;
    var nativeQuality = 0;

    final prepared = await SmartImageUploadService(
      supportDirectoryProvider: () async => tempDirectory,
      compressWebpFile: (path, maxDimension, quality) async {
        nativeCalled = true;
        nativeInputPath = path;
        nativeMaxDimension = maxDimension;
        nativeQuality = quality;
        return expected;
      },
    ).prepare(
      source.path,
      maxDimension: 2048,
      quality: 92,
      preferNativeWebP: true,
    );

    expect(nativeCalled, isTrue);
    expect(nativeInputPath, endsWith('.original.jpg'));
    expect(nativeMaxDimension, 2048);
    expect(nativeQuality, 92);
    expect(prepared.uploadPath, endsWith('.webp'));
    expect(prepared.uploadBytes, expected.length);
    expect(
      img.decodeImage(await File(prepared.uploadPath).readAsBytes()),
      isNotNull,
    );
  });

  test(
    'reuses an already prepared local WebP without copying it again',
    () async {
      final uploadDirectory = Directory('${tempDirectory.path}/drhair_uploads')
        ..createSync(recursive: true);
      final image = File('${uploadDirectory.path}/assessment.webp');
      await image.writeAsBytes([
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

      final prepared = await SmartImageUploadService(
        supportDirectoryProvider: () async => tempDirectory,
        compressFile: (_, _, _) async =>
            fail('Prepared WebP should be reused.'),
      ).prepare(image.path);

      expect(prepared.originalPath, image.path);
      expect(prepared.uploadPath, image.path);
      expect(prepared.optimizationStatus, 'webp_ready');
      expect(await uploadDirectory.list().length, 1);
    },
  );

  test('prepares a batch with bounded parallel WebP conversion', () async {
    final sources = <File>[];
    for (var index = 0; index < 3; index++) {
      final source = File('${tempDirectory.path}/scalp-$index.jpg');
      await source.writeAsBytes([0xff, 0xd8, 0xff, index]);
      sources.add(source);
    }
    var active = 0;
    var peakActive = 0;
    final twoStarted = Completer<void>();
    final release = Completer<void>();
    final raster = img.Image(width: 1, height: 1);
    final png = Uint8List.fromList(img.encodePng(raster));
    final service = SmartImageUploadService(
      supportDirectoryProvider: () async => tempDirectory,
      compressFile: (_, _, _) async {
        active++;
        if (active > peakActive) peakActive = active;
        if (active == 2 && !twoStarted.isCompleted) twoStarted.complete();
        await release.future;
        active--;
        return png;
      },
    );

    final preparing = service.prepareMany(sources.map((file) => file.path));
    await twoStarted.future.timeout(const Duration(seconds: 3));
    expect(active, 2);
    release.complete();
    final prepared = await preparing;

    expect(peakActive, 2);
    expect(prepared, hasLength(3));
    expect(
      prepared.every((image) => image.uploadPath.endsWith('.webp')),
      isTrue,
    );
  });

  test('converts even small byte uploads to WebP on the client', () async {
    final source = Uint8List.fromList([
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
    ]);
    var compressorCalled = false;
    final raster = img.Image(width: 1, height: 1);
    final png = Uint8List.fromList(img.encodePng(raster));
    final prepared = await SmartImageUploadService(
      compressBytes: (bytes, maxDimension, quality) async {
        compressorCalled = true;
        expect(quality, SmartImageUploadService.defaultQuality);
        return png;
      },
    ).prepareBytes(source, filename: 'avatar.png');
    expect(compressorCalled, isTrue);
    expect(prepared.filename, 'avatar.webp');
    expect(prepared.optimized, isTrue);
    expect(prepared.optimizationStatus, 'client_webp_prepared');
    expect(prepared.originalBytes, source.length);
    expect(prepared.uploadBytes, prepared.bytes.length);
    expect(img.decodeImage(prepared.bytes), isNotNull);
  });

  test(
    'keeps an already WebP byte upload without another conversion',
    () async {
      final source = Uint8List.fromList([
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
      final prepared = await SmartImageUploadService(
        compressBytes: (_, _, _) async =>
            fail('WebP should not be recompressed.'),
      ).prepareBytes(source, filename: 'avatar.webp');

      expect(prepared.optimized, isFalse);
      expect(prepared.filename, 'avatar.webp');
      expect(prepared.optimizationStatus, 'webp_ready');
      expect(prepared.bytes, source);
    },
  );

  test(
    'prepares images above the Cloudflare limit as validated WebP bytes',
    () async {
      final source = Uint8List(20 * 1024 * 1024 + 1);
      var compressorCalled = false;
      final prepared = await SmartImageUploadService(
        compressBytes: (_, maxDimension, quality) async {
          compressorCalled = true;
          expect(maxDimension, SmartImageUploadService.defaultMaxDimension);
          expect(quality, SmartImageUploadService.defaultQuality);
          final raster = img.Image(width: 1, height: 1);
          return Uint8List.fromList(img.encodePng(raster));
        },
      ).prepareBytes(source, filename: 'before.png');

      expect(compressorCalled, isTrue);
      expect(prepared.filename, 'before.webp');
      expect(prepared.optimized, isTrue);
      expect(prepared.optimizationStatus, 'client_webp_prepared');
      expect(prepared.originalBytes, source.length);
      expect(prepared.uploadBytes, prepared.bytes.length);
      expect(img.decodeImage(prepared.bytes), isNotNull);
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
      final source = Uint8List(20 * 1024 * 1024 + 1)
        ..setRange(0, png.length, png);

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
    final prepared = await SmartImageUploadService(
      compressBytes: (_, _, _) async => nativePng,
    ).prepareBytes(Uint8List(20 * 1024 * 1024 + 1), filename: 'phone.heic');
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
      await source.writeAsBytes(Uint8List(20 * 1024 * 1024 + 1));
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
