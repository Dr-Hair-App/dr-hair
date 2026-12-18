import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/utils/sdui_schedule.dart';

void main() {
  test('date-only schedules use UTC and preserve explicit offsets', () {
    expect(sduiScheduleInstant('2026-12-18'), DateTime.utc(2026, 12, 18));
    expect(sduiScheduleInstant('2026-12-18T00:00:00+05:30'), DateTime.utc(2026, 12, 17, 18, 30));
    expect(sduiScheduleInstant('invalid'), isNull);
  });
}
