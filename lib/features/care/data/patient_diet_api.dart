import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../domain/models/care_models.dart';

class PatientDietPlanResponse {
  final List<DietMeal> meals;
  final List<DietFoodSuggestion> suggestions;
  final String treatmentName;
  final String doctorName;

  const PatientDietPlanResponse({
    required this.meals,
    this.suggestions = const [],
    this.treatmentName = '',
    this.doctorName = '',
  });
}

class PatientDietApi {
  final Dio _dio;

  PatientDietApi({Dio? dio})
    : _dio = dio ?? DioClient(baseUrl: ApiEndpoints.backendBaseUrl).dio;

  Future<PatientDietPlanResponse> getPatientDietPlan(String token) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.patientDietPlan,
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ),
    );

    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    final rawMeals = data['diet_meals'] as List<dynamic>? ?? [];
    final meals = rawMeals
        .whereType<Map<String, dynamic>>()
        .map((m) => DietMeal.fromJson(m))
        .toList();
    final suggestions = (data['patient_diet_suggestions'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              DietFoodSuggestion.fromJson(Map<String, dynamic>.from(item)),
        )
        .where(
          (item) => item.id.isNotEmpty && item.name.isNotEmpty && item.active,
        )
        .toList();

    return PatientDietPlanResponse(
      meals: meals,
      suggestions: suggestions,
      treatmentName: data['treatment_name'] as String? ?? '',
      doctorName: data['doctor_name'] as String? ?? '',
    );
  }

  Future<void> savePatientDietSuggestions({
    required String token,
    required String referenceNo,
    required List<DietFoodSuggestion> suggestions,
  }) async {
    await _dio.put<Map<String, dynamic>>(
      '${ApiEndpoints.patientDietPlan}/suggestions',
      data: {
        'reference_no': referenceNo,
        'suggestions': suggestions.map((item) => item.toJson()).toList(),
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
  }
}
