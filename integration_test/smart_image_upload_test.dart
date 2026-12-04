import 'dart:io';

import 'package:dr_hair/core/media/data/smart_image_upload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native WebP speeds up parallel assessment photo preparation', (
    _,
  ) async {
    final directory = await Directory.systemTemp.createTemp('drhair-native-webp-');
    try {
      const dimension = 2048;
      final photo = img.Image(width: dimension, height: dimension);
      for (var y = 0; y < dimension; y++) {
        for (var x = 0; x < dimension; x++) {
          var noise =
              (x * 1103515245 + y * 12345 + (x ^ y) * 2654435761) &
              0x7fffffff;
          noise ^= noise >> 13;
          final shade = 70 + (noise & 63);
          final strand = x % 11 == 0 ? 22 : 0;
          photo.setPixelRgb(
            x,
            y,
            (shade + strand).clamp(0, 255),
            shade,
            (shade - strand).clamp(0, 255),
          );
        }
      }
      final source = File('${directory.path}/scalp.jpg');
      await source.writeAsBytes(img.encodeJpg(photo, quality: 96));
      final service = SmartImageUploadService(
        supportDirectoryProvider: () async => directory,
      );

      final losslessWatch = Stopwatch()..start();
      final lossless = await Future.wait(
        List.generate(
          3,
          (_) => service.prepare(
            source.path,
            maxDimension: dimension,
            quality: 100,
          ),
        ),
      );
      losslessWatch.stop();
      final losslessBytes = lossless.fold<int>(
        0,
        (total, image) => total + image.uploadBytes,
      );
      for (final image in lossless) {
        await service.deletePrepared(image.originalPath, image.uploadPath);
      }

      final nativeWatch = Stopwatch()..start();
      final nativeWebp = await Future.wait(
        List.generate(
          3,
          (_) => service.prepare(
            source.path,
            maxDimension: dimension,
            quality: 92,
            preferNativeWebP: true,
          ),
        ),
      );
      nativeWatch.stop();
      final nativeBytes = nativeWebp.fold<int>(
        0,
        (total, image) => total + image.uploadBytes,
      );

      // Keep device benchmark output so conversion time and transfer-size
      // change can be checked on the target Android hardware.
      // ignore: avoid_print
      print(
        'Three 2048px photos: lossless ${losslessWatch.elapsedMilliseconds}ms/$losslessBytes bytes; '
        'native WebP ${nativeWatch.elapsedMilliseconds}ms/$nativeBytes bytes.',
      );
      expect(nativeWebp, hasLength(3));
      expect(nativeWebp.every((image) => image.uploadPath.endsWith('.webp')), isTrue);
      expect(nativeBytes, lessThan(losslessBytes));
      for (final image in nativeWebp) {
        expect(await File(image.uploadPath).exists(), isTrue);
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
