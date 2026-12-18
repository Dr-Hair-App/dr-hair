// Date-only schedules use UTC midnight, matching the home layout API.
DateTime? sduiScheduleInstant(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return null;
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return DateTime.utc(date.year, date.month, date.day);
  }
  return date;
}
