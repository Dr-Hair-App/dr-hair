import 'dart:typed_data';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dr_hair/core/constants/api_endpoints.dart';
import 'package:dr_hair/features/hair_test/data/hair_image_detector.dart';
import 'package:dr_hair/features/hair_test/domain/models/hair_photo_analysis.dart';
import 'package:dr_hair/core/media/data/smart_image_upload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _jpgFixture() {
  final image = img.Image(width: 2, height: 2);
  image.setPixelRgb(0, 0, 80, 140, 200);
  return Uint8List.fromList(img.encodeJpg(image));
}

Uint8List _webpFixture() {
  final image = img.Image(width: 2, height: 2);
  image.setPixelRgb(0, 0, 80, 140, 200);
  return Uint8List.fromList(img.encodeWebP(image, lossless: true));
}

void main() {
  test(
    'posts the photo to the protected detector and parses its result',
    () async {
      final directory = await Directory.systemTemp.createTemp('hair-photo-');
      final image = File('${directory.path}/scalp.jpg');
      await image.writeAsBytes(_jpgFixture());
      final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.path, ApiEndpoints.hairTestDetectScalpImage);
            expect(
              options.headers['Authorization'],
              'Bearer synthetic-session-token',
            );
            expect(options.data, isA<FormData>());
            expect(
              (options.data as FormData).files.single.value.filename,
              endsWith('.webp'),
            );
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'message': 'ok',
                  'data': {
                    'is_hair': true,
                    'status': 'hairDetected',
                    'confidence': 0.97,
                    'message': 'Scalp verified.',
                    'details': 'Test response.',
                  },
                },
              ),
            );
          },
        ),
      );

      try {
        final result = await HairImageDetector.analyze(
          image.path,
          label: 'Crown / Top',
          sessionToken: 'synthetic-session-token',
          dioClient: dio,
          imageUploadService: SmartImageUploadService(
            supportDirectoryProvider: () async => directory,
          ),
        );

        expect(result.status, HairDetectionStatus.hairDetected);
        expect(result.confidence, 0.97);
        expect(result.message, 'Scalp verified.');
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );

  test('sends one frontend WebP for verify-before-store', () async {
    final directory = await Directory.systemTemp.createTemp('hair-store-');
    final image = File('${directory.path}/scalp.webp');
    await image.writeAsBytes(_webpFixture());
    final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, ApiEndpoints.hairTestVerifyAndStorePhoto);
          expect(options.headers['Authorization'], 'Bearer patient-token');
          final form = options.data as FormData;
          expect(form.fields.map((field) => field.key), contains('label'));
          expect(form.files.map((file) => file.key), ['image']);
          expect(
            form.files.map((file) => file.value.filename),
            everyElement(endsWith('.webp')),
          );
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'data': {
                  'status': 'hairDetected',
                  'confidence': 0.96,
                  'message': 'Photo verified and stored.',
                  'asset_url': '/api/v1/media/assets/asset-123',
                },
              },
            ),
          );
        },
      ),
    );
    try {
      final result = await HairImageDetector.analyze(
        image.path,
        originalUploadPath: image.path,
        label: 'Front Hairline',
        sessionToken: 'patient-token',
        dioClient: dio,
        imageUploadService: SmartImageUploadService(
          supportDirectoryProvider: () async => directory,
        ),
      );
      expect(result.status, HairDetectionStatus.hairDetected);
      expect(result.assetUrl, '/api/v1/media/assets/asset-123');
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('reports multipart upload progress to the caller', () async {
    final directory = await Directory.systemTemp.createTemp('hair-progress-');
    final image = File('${directory.path}/scalp.webp');
    await image.writeAsBytes(_webpFixture());
    final progress = <double>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.onSendProgress?.call(50, 100);
          options.onSendProgress?.call(100, 100);
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'data': {
                  'status': 'hairDetected',
                  'confidence': 0.95,
                  'message': 'Scalp confirmed.',
                  'asset_url': '/api/v1/media/assets/progress',
                },
              },
            ),
          );
        },
      ),
    );

    try {
      await HairImageDetector.analyze(
        image.path,
        originalUploadPath: image.path,
        dioClient: dio,
        imageUploadService: SmartImageUploadService(
          supportDirectoryProvider: () async => directory,
        ),
        onUploadProgress: (value) => progress.add(value),
      );

      expect(progress, [0.5, 1.0]);
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('treats legacy identity verdict as unavailable', () async {
    final directory = await Directory.systemTemp.createTemp('hair-mismatch-');
    final targetImage = File('${directory.path}/target.jpg');
    await targetImage.writeAsBytes(_jpgFixture());
    final referenceImage = File('${directory.path}/reference.jpg');
    await referenceImage.writeAsBytes(_jpgFixture());

    final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, ApiEndpoints.hairTestDetectScalpImage);
          final formData = options.data as FormData;
          final fields = formData.fields.map((e) => e.key).toList();
          final files = formData.files.map((e) => e.key).toList();
          expect(fields, contains('label'));
          expect(files, containsAll(['image', 'reference_image']));
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'message': 'ok',
                'data': {
                  'is_hair': false,
                  'status': 'personMismatch',
                  'confidence': 0.95,
                  'same_person': false,
                  'message': 'Photos appear to be of different people. Please ensure all 5 scalp views are yours.',
                  'details': 'Hair color does not match reference photo.',
                },
              },
            ),
          );
        },
      ),
    );

    try {
      final result = await HairImageDetector.analyze(
        targetImage.path,
        label: 'Crown / Top',
        referencePhotoPath: referenceImage.path,
        sessionToken: 'synthetic-session-token',
        dioClient: dio,
        imageUploadService: SmartImageUploadService(
          supportDirectoryProvider: () async => directory,
        ),
      );

      expect(result.status, HairDetectionStatus.verificationUnavailable);
      expect(result.isPersonMismatch, isFalse);
      expect(result.isHair, isFalse);
      expect(result.confidence, 0);
      expect(result.message, isNot(contains('different people')));
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test(
    'maps verifier service failures to unavailable without a false verdict',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hair-photo-error-',
      );
      final image = File('${directory.path}/scalp.jpg');
      await image.writeAsBytes(_jpgFixture());
      final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 503,
                data: {'message': 'synthetic unavailable'},
              ),
              type: DioExceptionType.badResponse,
            ),
          ),
        ),
      );

      try {
        final result = await HairImageDetector.analyze(
          image.path,
          label: 'Front Hairline',
          sessionToken: 'synthetic-session-token',
          dioClient: dio,
          imageUploadService: SmartImageUploadService(
            supportDirectoryProvider: () async => directory,
          ),
        );
        expect(result.status, HairDetectionStatus.verificationUnavailable);
        expect(result.isHair, isFalse);
        expect(result.confidence, 0);
        expect(result.message, contains('temporarily unavailable'));
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );

  test('converts direct detector uploads to WebP before sending', () async {
    final directory = await Directory.systemTemp.createTemp('hair-webp-');
    final image = File('${directory.path}/scalp.jpg');
    await image.writeAsBytes(_jpgFixture());
    final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final form = options.data as FormData;
          expect(form.files.single.value.filename, endsWith('.webp'));
          expect(form.files.single.key, 'image');
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'data': {
                  'status': 'hairDetected',
                  'confidence': 0.9,
                  'message': 'ok',
                },
              },
            ),
          );
        },
      ),
    );
    try {
      final result = await HairImageDetector.analyze(
        image.path,
        dioClient: dio,
        imageUploadService: SmartImageUploadService(
          supportDirectoryProvider: () async => directory,
        ),
      );
      expect(result.status, HairDetectionStatus.hairDetected);
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
