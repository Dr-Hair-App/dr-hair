import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';

class PatientAppointmentApi {
  final Dio _dio;

  PatientAppointmentApi({Dio? dio})
    : _dio = dio ?? DioClient(baseUrl: ApiEndpoints.backendBaseUrl).dio;

  Options _authorized(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  Future<List<Map<String, dynamic>>> list(String token) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.patientAppointments,
      options: _authorized(token),
    );
    final data = response.data?['data'];
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('Appointment list response is invalid.');
    }
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> getBillingConfig(String? token) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.patientAppointmentBillingConfig,
      options: token != null && token.isNotEmpty ? _authorized(token) : null,
    );
    return _readData(response.data);
  }

  Future<Map<String, dynamic>> getAvailability({
    required DateTime from,
    required DateTime to,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.appointmentAvailability,
      queryParameters: {'from': _dateKey(from), 'to': _dateKey(to)},
    );
    return _readData(response.data);
  }

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> createPaymentIntent({
    required String token,
    required DateTime startsAt,
    required String reason,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.patientAppointmentCreatePaymentIntent,
      data: {'starts_at': startsAt.toUtc().toIso8601String(), 'reason': reason},
      options: _authorized(token),
    );
    return _readData(response.data);
  }

  Future<Map<String, dynamic>> verifyAndBook({
    required String token,
    required DateTime startsAt,
    required String reason,
    required String cashfreeOrderId,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.patientAppointmentVerifyAndBook,
      data: {
        'starts_at': startsAt.toUtc().toIso8601String(),
        'reason': reason,
        'cashfree_order_id': cashfreeOrderId,
      },
      options: _authorized(token),
    );
    return _readData(response.data);
  }

  Future<Map<String, dynamic>> create({
    required String token,
    required DateTime startsAt,
    required String reason,
    String paymentMethod = 'Pay at clinic',
  }) => _create(
    token: token,
    startsAt: startsAt,
    reason: reason,
    paymentMethod: paymentMethod,
  );

  Future<Map<String, dynamic>> createWithWallet({
    required String token,
    required DateTime startsAt,
    required String reason,
    required int amountPaise,
  }) => _create(
    token: token,
    startsAt: startsAt,
    reason: reason,
    paymentMethod: 'Wallet',
    walletAmountPaise: amountPaise,
  );

  Future<Map<String, dynamic>> _create({
    required String token,
    required DateTime startsAt,
    required String reason,
    required String paymentMethod,
    int? walletAmountPaise,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.patientAppointments,
      data: {
        'starts_at': startsAt.toUtc().toIso8601String(),
        'reason': reason,
        'payment_method': paymentMethod,
        'wallet_amount_paise': ?walletAmountPaise,
      },
      options: _authorized(token),
    );
    return _readData(response.data);
  }

  Future<Map<String, dynamic>> update({
    required String token,
    required String appointmentId,
    required Map<String, dynamic> data,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      ApiEndpoints.patientAppointmentById(appointmentId),
      data: data,
      options: _authorized(token),
    );
    return _readData(response.data);
  }

  Map<String, dynamic> _readData(Map<String, dynamic>? envelope) {
    final data = envelope?['data'];
    if (data is! Map) {
      throw const FormatException('Appointment response is invalid.');
    }
    return Map<String, dynamic>.from(data);
  }
}
