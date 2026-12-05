// A gift reminder's countdown is in calendar days. Found on device in the
// 2026-12-01 E2E run: a reminder for today, a few minutes after midnight,
// read "Next: December 01, 2027 · 364 days left".

import 'package:days_together/features/gift_reminders/domain/entities/gift_reminder_model.dart';
import 'package:flutter_test/flutter_test.dart';

GiftReminder _on(DateTime date) => GiftReminder(title: 'Gift', date: date);

void main() {
  final justAfterMidnight = DateTime(2026, 12, 1, 0, 41);

  test('a reminder for today is today, whatever the time', () {
    final r = _on(DateTime(2026, 12, 1));
    expect(r.daysUntilFrom(justAfterMidnight), 0);
    expect(r.nextOccurrenceFrom(justAfterMidnight).year, 2026);
    expect(r.daysUntilFrom(DateTime(2026, 12, 1, 23, 59)), 0);
  });

  test('a day already past this year moves to next year', () {
    final r = _on(DateTime(2024, 11, 30));
    expect(r.nextOccurrenceFrom(justAfterMidnight), DateTime(2027, 11, 30));
    expect(r.daysUntilFrom(justAfterMidnight), 364);
  });

  test('counts whole days, not 24-hour blocks', () {
    // 23 hours away is still "tomorrow", not 0 days.
    final r = _on(DateTime(2025, 12, 2));
    expect(r.daysUntilFrom(DateTime(2026, 12, 1, 23, 0)), 1);
    expect(r.daysUntilFrom(justAfterMidnight), 1);
  });

  test('29 February lands on the 28th in a non-leap year', () {
    final r = _on(DateTime(2024, 2, 29));
    expect(r.nextOccurrenceFrom(justAfterMidnight), DateTime(2027, 2, 28));
    expect(r.nextOccurrenceFrom(DateTime(2027, 12, 1)), DateTime(2028, 2, 29));
  });
}
