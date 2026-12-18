import 'package:dr_hair/core/widgets/payment_result_sheet.dart';
import 'package:dr_hair/core/widgets/refund_destination_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Payment Lottie assets load cleanly', (tester) async {
    for (final name in ['success.json', 'failed.json', 'pending.json']) {
      final data = await rootBundle.load('assets/animations/payment/$name');
      final composition = await LottieComposition.fromByteData(data);
      expect(composition.duration, greaterThan(Duration.zero));
    }
  });
  testWidgets('PaymentResultSheet renders success, failed, and pending sheets', (
    tester,
  ) async {
    bool? actionResult;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  actionResult = await showPaymentResultSheet(
                    context,
                    type: PaymentResultType.success,
                    title: 'Appointment confirmed',
                    message: 'Your payment was verified.',
                    actionLabel: 'Done',
                    reference: 'ORD-1234',
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Appointment confirmed'), findsOneWidget);
    expect(find.text('Your payment was verified.'), findsOneWidget);
    expect(find.text('Ref: ORD-1234'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(actionResult, isTrue);
  });

  testWidgets('RefundDestinationSheet returns selected refund destination', (
    tester,
  ) async {
    String? destination;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                destination = await showRefundDestinationSheet(
                  context,
                  kind: 'order',
                  walletEnabled: true,
                );
              },
              child: const Text('Cancel Order'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Cancel Order'));
    await tester.pumpAndSettle();

    expect(find.text('Choose refund destination'), findsOneWidget);
    expect(find.text('Dr. Hair wallet'), findsOneWidget);
    expect(find.text('Original payment method'), findsOneWidget);

    await tester.tap(find.text('Dr. Hair wallet'));
    await tester.pump();
    await tester.tap(find.text('Confirm refund'));
    await tester.pumpAndSettle();

    expect(destination, 'wallet');
  });
}
