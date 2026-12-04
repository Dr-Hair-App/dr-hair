import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dr_hair/core/media/data/smart_image_upload_service.dart';
import 'package:dr_hair/features/care/data/patient_progress_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test(
    'prepares each progress photo as WebP before making the request',
    () async {
      final directory = await Directory.systemTemp.createTemp('progress-api-');
      final source = File('${directory.path}/front.jpg');
      await source.writeAsBytes(img.encodeJpg(img.Image(width: 2, height: 2)));
      final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final form = options.data as FormData;
            expect(form.files.single.key, 'photo_front');
            expect(form.files.single.value.filename, endsWith('.webp'));
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: const {'status': 'success'},
              ),
            );
          },
        ),
      );

      try {
        await PatientProgressApi(
          dio: dio,
          imageUploadService: SmartImageUploadService(
            supportDirectoryProvider: () async => directory,
          ),
        ).createCheckIn(
          token: 'test-token',
          id: 'check-in',
          date: DateTime.utc(2026),
          photoPaths: {'front': source.path},
          scalpRegion: 'front',
          sheddingLevel: 'low',
          notes: '',
          densityRating: 3,
        );

        expect(
          await Directory('${directory.path}/drhair_uploads').list().toList(),
          isEmpty,
        );
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );
}
