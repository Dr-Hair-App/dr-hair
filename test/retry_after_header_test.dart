import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/network/dio_client.dart';

void main() {
  test('ambiguous retry headers do not interrupt retries', () {
    expect(parseRetryAfterSeconds(['2']), 2);
    expect(parseRetryAfterSeconds(['1', '2']), isNull);
    expect(parseRetryAfterSeconds(null), isNull);
  });
}
