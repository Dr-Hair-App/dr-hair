import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dr_hair/core/payment/cashfree_payment_service.dart';

const _cashfreeChannel = MethodChannel('flutter_cashfree_pg_sdk');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CashfreePaymentService', () {
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_cashfreeChannel, null);
    });

    test('parses sandbox session returned by backend without exposing secrets', () {
      final session = CashfreePaymentSession.fromJson({
        'order_id': 'cf_ord_9876543210',
        'payment_session_id': 'session_sandbox_test_token_123',
        'order_amount': 799,
        'order_currency': 'INR',
        'environment': 'TEST',
        'CASHFREE_SECRET_KEY': 'should-not-be-returned-to-the-app',
      });

      expect(session.isValid, isTrue);
      expect(session.orderId, 'cf_ord_9876543210');
      expect(session.paymentSessionId, 'session_sandbox_test_token_123');
      expect(session.orderAmount, 799);
      expect(session.orderCurrency, 'INR');
      expect(session.environment, CashfreeEnvironment.sandbox);
      expect(session.extraData.containsKey('CASHFREE_SECRET_KEY'), isFalse);
    });

    test('rejects invalid session missing order id or payment session id', () {
      expect(CashfreePaymentSession.fromJson({
        'order_id': '',
        'payment_session_id': 'session_token',
      }).isValid, isFalse);
      expect(CashfreePaymentSession.fromJson({
        'order_id': 'cf_ord_1',
        'payment_session_id': '',
      }).isValid, isFalse);
    });

    testWidgets('opens the Cashfree SDK with the sandbox session and returns an untrusted success signal', (tester) async {
      final methodCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_cashfreeChannel, (call) async {
        methodCalls.add(call);
        if (call.method == 'doWebPayment') {
          return jsonEncode({'status': 'success', 'data': {'order_id': 'cf_ord_paid_test'}});
        }
        return null;
      });

      final service = CashfreePaymentService();
      CashfreePaymentResult? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => Scaffold(body: TextButton(
          onPressed: () async {
            result = await service.launchPaymentSession(
              context: context,
              session: const CashfreePaymentSession(
                orderId: 'cf_ord_paid_test',
                paymentSessionId: 'session_sandbox_test',
              ),
            );
          },
          child: const Text('Start checkout'),
        ))),
      ));

      await tester.tap(find.text('Start checkout'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(result?.isSuccess, isTrue);
      expect(result?.orderId, 'cf_ord_paid_test');
      expect(result?.referenceId, 'cf_ord_paid_test');
      final paymentCall = methodCalls.firstWhere((call) => call.method == 'doWebPayment');
      expect(paymentCall.arguments['session']['environment'], 'SANDBOX');
      expect(paymentCall.arguments['session']['payment_session_id'], 'session_sandbox_test');
      expect(paymentCall.arguments['theme']['navigationBarBackgroundColor'], '#1A365D');
      expect(paymentCall.arguments['theme']['navigationBarTextColor'], '#FFFFFF');
      expect(paymentCall.arguments['theme']['buttonBackgroundColor'], '#1A365D');
      expect(paymentCall.arguments['theme']['buttonTextColor'], '#FFFFFF');
      expect(paymentCall.arguments['theme']['primaryTextColor'], '#1A365D');
      expect(paymentCall.arguments['theme']['secondaryTextColor'], '#596E8C');
    });

    testWidgets('rejects a Cashfree SDK success callback for another order', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_cashfreeChannel, (call) async {
        if (call.method == 'doWebPayment') {
          return jsonEncode({'status': 'success', 'data': {'order_id': 'other_order'}});
        }
        return null;
      });

      CashfreePaymentResult? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => Scaffold(body: TextButton(
          onPressed: () async {
            result = await CashfreePaymentService().launchPaymentSession(
              context: context,
              session: const CashfreePaymentSession(orderId: 'expected_order', paymentSessionId: 'session'),
            );
          },
          child: const Text('Start checkout'),
        ))),
      ));
      await tester.tap(find.text('Start checkout'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(result?.isFailed, isTrue);
      expect(result?.message, contains('different order'));
    });
  });
}
