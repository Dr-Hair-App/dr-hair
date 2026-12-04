import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/media/data/smart_image_upload_service.dart';
import '../../../core/network/dio_client.dart';

class PatientProgressApi {
  final Dio _dio;
  final SmartImageUploadService _imageUploadService;

  PatientProgressApi({Dio? dio, SmartImageUploadService? imageUploadService})
    : _dio = dio ?? DioClient(baseUrl: ApiEndpoints.backendBaseUrl).dio,
      _imageUploadService =
          imageUploadService ?? const SmartImageUploadService();

  Future<void> createCheckIn({
    required String token,
    required String id,
    required DateTime date,
    required Map<String, String> photoPaths,
    required String scalpRegion,
    required String sheddingLevel,
    required String notes,
    required int densityRating,
  }) async {
    final formData = FormData();
    formData.fields.add(
      MapEntry(
        'payload',
        jsonEncode({
          'id': id,
          'date': date.toIso8601String(),
          'scalp_region': scalpRegion,
          'shedding_level': sheddingLevel,
          'notes': notes,
          'density_rating': densityRating,
        }),
      ),
    );
    final entries = photoPaths.entries.toList(growable: false);
    final prepared = await _imageUploadService.prepareMany(
      entries.map((entry) => entry.value),
      parallelism: SmartImageUploadService.defaultParallelism,
    );
    try {
      for (var index = 0; index < entries.length; index++) {
        final image = prepared[index];
        formData.files.add(
          MapEntry(
            'photo_${entries[index].key}',
            await MultipartFile.fromFile(
              image.uploadPath,
              filename: File(image.uploadPath).uri.pathSegments.last,
            ),
          ),
        );
      }
      await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.patientProgressCheckins,
        data: formData,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } finally {
      for (var index = 0; index < prepared.length; index++) {
        final image = prepared[index];
        if (image.originalPath != entries[index].value) {
          await _imageUploadService.deletePrepared(
            image.originalPath,
            image.uploadPath,
          );
        }
      }
    }
  }

  Future<List<Map<String, dynamic>>> listCheckIns({
    required String token,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.patientProgressCheckins,
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    final data = response.data?['data'];
    final items = data is Map ? data['items'] : null;
    if (items is! List) return [];
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> deleteCheckIn({
    required String token,
    required String checkInId,
  }) async {
    await _dio.delete<Map<String, dynamic>>(
      ApiEndpoints.patientProgressCheckinById(checkInId),
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }
}
