import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dr_hair/features/care/domain/models/care_models.dart';
import 'package:dr_hair/features/care/domain/models/order_tracking_progress.dart';
import 'package:dr_hair/features/care/presentation/widgets/order_progress_stepper.dart';

CareOrder testOrder({
  String status = 'Preparing',
  String shiprocketStatus = '',
}) => CareOrder(
  orderId: 'ORD-TEST-1',
  orderDate: '2026-11-23T10:00:00.000Z',
  estimatedDelivery: '',
  status: status,
  currentStep: 1,
  shiprocketStatus: shiprocketStatus,
  courierName: '',
  trackingNumber: 'AWB-TEST',
  deliveryAddress: 'Test address',
  items: const ['Test item'],
  totalAmount: 100,
);

void main() {
  group('patient order response mapping', () {
    test(
      'maps cancellation reason, captured payment, and Cashfree refund state',
      () {
        final order = CareOrder.fromJson({
          'order_id': 'ORD-1',
          'pricing': {'total': 100.50},
          'payment': {
            'gateway': 'cashfree',
            'payment_status': 'Partially refunded',
            'refund_status': 'pending',
            'refund_amount': 25.25,
            'refund_pending_amount': 10.00,
            'refunds': [
              {'id': 'rf_1', 'amount': 25.25, 'status': 'processed'},
            ],
          },
          'fulfillment': {
            'status': 'Cancelled',
            'cancellation_reason': 'Address issue',
            'shiprocket_status': 'cancelled',
          },
          'timeline': [
            {'label': 'Order placed', 'timestamp': '2026-11-20T10:00:00Z'},
          ],
        });

        expect(order.totalAmount, 100);
        expect(order.status, 'Cancelled');
        expect(order.cancellationReason, 'Address issue');
        expect(order.paymentGateway, 'cashfree');
        expect(order.paymentStatus, 'Partially refunded');
        expect(order.refundAmount, 25.25);
        expect(order.refundPendingAmount, 10);
        expect(order.refunds!.single.status, 'processed');
        expect(order.history!.single.label, 'Order placed');
      },
    );

    test(
      'tolerates absent and null optional API fields without inventing ETA',
      () {
        final order = CareOrder.fromJson({
          'order_id': 'ORD-2',
          'fulfillment': {
            'status': 'New',
            'shiprocket_eta': null,
            'cancellation_reason': null,
          },
          'payment': {'payment_status': null, 'refunds': null},
        });

        expect(order.estimatedDelivery, isEmpty);
        expect(order.cancellationReason, isEmpty);
        expect(order.paymentStatus, 'Pending');
        expect(order.refunds, isEmpty);
      },
    );
  });

  group('Shiprocket progress resolution', () {
    test(
      'maps provider pickup, transit, OFD, and delivered updates to steps',
      () {
        for (final (status, index) in [
          ('Preparing', 1),
          ('In Transit', 2),
          ('OUT_FOR_DELIVERY', 3),
          ('Delivered', 4),
        ]) {
          expect(
            resolveOrderTrackingProgress(
              testOrder(status: status, shiprocketStatus: status),
              null,
            ).currentIndex,
            index,
            reason: status,
          );
        }
      },
    );

    test('negative and reverse scans never show delivered', () {
      for (final status in [
        'Undelivered',
        'Not delivered',
        'RTO Delivered',
        'Return delivered',
      ]) {
        final progress = resolveOrderTrackingProgress(
          testOrder(status: 'Shipped', shiprocketStatus: status),
          null,
        );
        expect(progress.currentIndex, isNot(4), reason: status);
      }
    });

    test('shows cancelled orders as terminal rather than in transit', () {
      final progress = resolveOrderTrackingProgress(
        testOrder(status: 'Cancelled'),
        null,
      );

      expect(progress.isCancelled, isTrue);
      expect(progress.currentIndex, -1);
    });

    test(
      'handles a pre-reload order object whose newly added fields are null',
      () {
        final order = CareOrder(
          orderId: 'ORD-OLD-INSTANCE',
          orderDate: '',
          estimatedDelivery: '',
          status: 'Preparing',
          currentStep: 1,
          courierName: '',
          trackingNumber: '',
          deliveryAddress: '',
          items: const [],
          totalAmount: 0,
          shiprocketStatus: null,
          cancellationReason: null,
          paymentStatus: null,
          paymentGateway: null,
          refundStatus: null,
          refundAmount: null,
          refundPendingAmount: null,
          refunds: null,
          history: null,
        );

        expect(resolveOrderTrackingProgress(order, null).currentIndex, 1);
        expect(order.toJson()['paymentStatus'], 'Pending');
      },
    );

    testWidgets('renders the five Shiprocket delivery steps and current scan', (
      tester,
    ) async {
      final tracking = CareOrderTracking.fromJson({
        'current_status': 'Out for delivery',
        'events': [
          {'status': 'Out for delivery', 'activity': 'Courier is nearby'},
        ],
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderProgressStepper(order: testOrder(), tracking: tracking),
          ),
        ),
      );

      for (final label in orderTrackingSteps) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Out for delivery'), findsOneWidget);
    });
  });
}
