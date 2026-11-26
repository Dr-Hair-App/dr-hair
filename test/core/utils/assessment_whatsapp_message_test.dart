import 'package:dr_hair/core/utils/whatsapp_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('guidance message omits unavailable assessment values', () {
    final message = WhatsAppLauncher.assessmentGuidanceMessage(
      patientName: 'Synthetic patient',
      patientId: 'TEST',
      referenceNo: 'TEST-REF',
    );
    expect(message, isNot(contains('70/100')));
    expect(message, isNot(contains('Stage:')));
    expect(message, isNot(contains('Primary Concern:')));
    expect(message, contains('TEST-REF'));
  });
}
