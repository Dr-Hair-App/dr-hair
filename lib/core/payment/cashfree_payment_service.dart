import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:url_launcher/url_launcher.dart';

enum CashfreeEnvironment { sandbox, production }
enum CashfreePaymentStatus { success, cancelled, failed }

class CashfreePaymentSession {
  final String orderId;
  final String paymentSessionId;
  final num? orderAmount;
  final String orderCurrency;
  final CashfreeEnvironment environment;
  final Map<String, dynamic> extraData;

  const CashfreePaymentSession({
    required this.orderId,
    required this.paymentSessionId,
    this.orderAmount,
    this.orderCurrency = 'INR',
    this.environment = CashfreeEnvironment.sandbox,
    this.extraData = const {},
  });

  factory CashfreePaymentSession.fromJson(Map<String, dynamic> json) {
    final rawEnv = json['environment']?.toString().toUpperCase() ?? 'TEST';
    final safeExtraData = Map<String, dynamic>.fromEntries(
      json.entries.where((entry) {
        final key = entry.key.toLowerCase();
        return !key.contains('secret') && !key.contains('password');
      }),
    );
    return CashfreePaymentSession(
      orderId: (json['orderId'] ??
              json['order_id'] ??
              json['intentId'] ??
              json['payment_intent_id'] ??
              json['paymentIntentId'] ??
              '')
          .toString(),
      paymentSessionId: (json['paymentSessionId'] ??
              json['payment_session_id'] ??
              json['session_id'] ??
              '')
          .toString(),
      orderAmount: json['amount'] as num? ?? json['order_amount'] as num?,
      orderCurrency: json['currency']?.toString() ??
          json['order_currency']?.toString() ??
          'INR',
      environment: rawEnv.contains('PROD')
          ? CashfreeEnvironment.production
          : CashfreeEnvironment.sandbox,
      extraData: safeExtraData,
    );
  }

  bool get isValid => orderId.isNotEmpty && paymentSessionId.isNotEmpty;
}

class CashfreePaymentResult {
  final CashfreePaymentStatus status;
  final String orderId;
  final String? referenceId;
  final String? message;
  const CashfreePaymentResult({
    required this.status,
    required this.orderId,
    this.referenceId,
    this.message,
  });
  bool get isSuccess => status == CashfreePaymentStatus.success;
  bool get isCancelled => status == CashfreePaymentStatus.cancelled;
  bool get isFailed => status == CashfreePaymentStatus.failed;
}

/// Opens Cashfree checkout with a server-created session. SDK callbacks are
/// signals only; callers must verify the order on the backend.
class CashfreePaymentService {
  static const _brandNavy = '#1A365D';
  static const _brandSlate = '#596E8C';
  static const _white = '#FFFFFF';

  static CashfreePaymentService? _instance;
  static CashfreePaymentService get instance =>
      _instance ??= CashfreePaymentService();

  @visibleForTesting
  static void setMockInstance(CashfreePaymentService mock) {
    _instance = mock;
  }

  Future<CashfreePaymentResult> launchPaymentSession({
    required BuildContext context,
    required CashfreePaymentSession session,
  }) async {
    if (!session.isValid) {
      return CashfreePaymentResult(
        status: CashfreePaymentStatus.failed,
        orderId: session.orderId,
        message: 'Cashfree payment session is incomplete.',
      );
    }
    if (!context.mounted) {
      return CashfreePaymentResult(
        status: CashfreePaymentStatus.failed,
        orderId: session.orderId,
        message: 'Checkout could not open because this screen was closed.',
      );
    }

    final baseUrl = session.environment == CashfreeEnvironment.production
        ? 'https://payments.cashfree.com/order/#'
        : 'https://payments-test.cashfree.com/order/#';
    final checkoutUri = Uri.parse('$baseUrl${session.paymentSessionId}');

    // Web checkout support: on Web, launch the official Cashfree checkout URL
    if (kIsWeb) {
      try {
        final launched = await launchUrl(
          checkoutUri,
          mode: LaunchMode.platformDefault,
          webOnlyWindowName: '_self',
        );
        if (!launched) {
          return CashfreePaymentResult(
            status: CashfreePaymentStatus.failed,
            orderId: session.orderId,
            message: 'Could not open Cashfree checkout window.',
          );
        }
        return CashfreePaymentResult(
          status: CashfreePaymentStatus.success,
          orderId: session.orderId,
          referenceId: session.orderId,
        );
      } catch (error) {
        return CashfreePaymentResult(
          status: CashfreePaymentStatus.failed,
          orderId: session.orderId,
          message: 'Could not open Cashfree checkout: $error',
        );
      }
    }

    final result = Completer<CashfreePaymentResult>();
    final gateway = CFPaymentGatewayService();
    gateway.setCallback(
      (returnedOrderId) {
        if (result.isCompleted) return;
        if (returnedOrderId != session.orderId) {
          result.complete(
            CashfreePaymentResult(
              status: CashfreePaymentStatus.failed,
              orderId: session.orderId,
              message: 'Cashfree returned a different order reference.',
            ),
          );
          return;
        }
        result.complete(
          CashfreePaymentResult(
            status: CashfreePaymentStatus.success,
            orderId: returnedOrderId,
            referenceId: returnedOrderId,
          ),
        );
      },
      (CFErrorResponse error, String returnedOrderId) {
        if (result.isCompleted) return;
        final message =
            error.getMessage() ?? 'Cashfree could not complete payment.';
        final cancelled = '${error.getStatus()} ${error.getCode()} $message'
            .toLowerCase()
            .contains('cancel');
        result.complete(
          CashfreePaymentResult(
            status: cancelled
                ? CashfreePaymentStatus.cancelled
                : CashfreePaymentStatus.failed,
            orderId: returnedOrderId.isEmpty
                ? session.orderId
                : returnedOrderId,
            message: message,
          ),
        );
      },
    );

    try {
      final cfSession = CFSessionBuilder()
          .setEnvironment(
            session.environment == CashfreeEnvironment.production
                ? CFEnvironment.PRODUCTION
                : CFEnvironment.SANDBOX,
          )
          .setOrderId(session.orderId)
          .setPaymentSessionId(session.paymentSessionId)
          .build();
      final theme = CFThemeBuilder()
          .setPrimaryTextColor(_brandNavy)
          .setSecondaryTextColor(_brandSlate)
          .setNavigationBarBackgroundColorColor(_brandNavy)
          .setNavigationBarTextColor(_white)
          .setButtonBackgroundColor(_brandNavy)
          .setButtonTextColor(_white)
          .build();
      final payment = CFWebCheckoutPaymentBuilder()
          .setSession(cfSession)
          .setTheme(theme)
          .build();
      gateway.doPayment(payment);
    } catch (error) {
      // Graceful fallback to browser/web checkout if native SDK is unavailable
      try {
        final launched = await launchUrl(
          checkoutUri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          return CashfreePaymentResult(
            status: CashfreePaymentStatus.success,
            orderId: session.orderId,
            referenceId: session.orderId,
          );
        }
      } catch (_) {}
      return CashfreePaymentResult(
        status: CashfreePaymentStatus.failed,
        orderId: session.orderId,
        message: 'Could not open Cashfree checkout: $error',
      );
    }
    return result.future;
  }
}
