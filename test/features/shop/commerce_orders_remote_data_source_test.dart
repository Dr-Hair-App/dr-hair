import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dr_hair/features/shop/data/datasources/commerce_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _OrdersAdapter implements HttpClientAdapter {
  _OrdersAdapter(this.responseBody, {this.statusCode = 200});

  final String responseBody;
  final int statusCode;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      responseBody,
      statusCode,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

const _order = {
  'order_id': 'ORD-TEST-1',
  'created_at': '2026-11-20T10:00:00.000Z',
  'items': [
    {'title': 'Test serum', 'quantity': 1},
  ],
  'pricing': {'total': 100},
  'payment': {
    'gateway': 'cashfree',
    'payment_status': 'Paid',
    'refund_status': 'pending',
    'refund_amount': 0,
    'refund_pending_amount': 25,
  },
  'fulfillment': {
    'status': 'Cancelled',
    'cancellation_reason': 'Address issue',
    'shiprocket_status': 'cancelled',
  },
};

void main() {
  test('GET patient orders parses cancellation and refund state from the API', () async {
    final adapter = _OrdersAdapter(jsonEncode({
      'status': 'success',
      'data': {'items': [_order]},
    }));
    final dio = Dio()..httpClientAdapter = adapter;
    final dataSource = CommerceRemoteDataSource(dio: dio);

    final orders = await dataSource.fetchPatientOrders(token: 'test-token');

    expect(adapter.lastRequest?.method, 'GET');
    expect(adapter.lastRequest?.queryParameters, {'page': 1, 'limit': 20});
    expect(orders.single.cancellationReason, 'Address issue');
    expect(orders.single.paymentStatus, 'Paid');
    expect(orders.single.refundPendingAmount, 25);
  });

  test('POST patient cancellation sends the selected reason to the API', () async {
    final adapter = _OrdersAdapter(jsonEncode({
      'status': 'success',
      'data': _order,
    }));
    final dio = Dio()..httpClientAdapter = adapter;
    final dataSource = CommerceRemoteDataSource(dio: dio);

    await dataSource.cancelOrder(
      token: 'test-token',
      orderId: 'ORD-TEST-1',
      reason: 'Address issue',
    );

    expect(adapter.lastRequest?.method, 'POST');
    expect(adapter.lastRequest?.data, {'reason': 'Address issue'});
  });

  test('GET patient orders surfaces API errors instead of showing a false empty list', () async {
    final adapter = _OrdersAdapter(
      jsonEncode({'status': 'error', 'message': 'Service unavailable'}),
      statusCode: 503,
    );
    final dio = Dio()..httpClientAdapter = adapter;
    final dataSource = CommerceRemoteDataSource(dio: dio);

    await expectLater(
      dataSource.fetchPatientOrders(token: 'test-token'),
      throwsA(isA<DioException>()),
    );
  });
}
