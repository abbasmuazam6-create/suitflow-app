import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/utils/date_ranges.dart';

void main() {
  // Saturday 5 December 2026.
  final now = DateTime(2026, 12, 5, 15, 30);

  test('today is one day', () {
    final span = DateRanges.today(now);
    expect(span.from, DateTime(2026, 12, 5));
    expect(span.to, DateTime(2026, 12, 5));
  });

  test('this week runs from Monday to today', () {
    final span = DateRanges.thisWeek(now);
    expect(span.from, DateTime(2026, 11, 30));
    expect(span.to, DateTime(2026, 12, 5));
  });

  test('this month runs from the 1st to today', () {
    final span = DateRanges.thisMonth(now);
    expect(span.from, DateTime(2026, 12));
    expect(span.to, DateTime(2026, 12, 5));
  });

  test('last 30 days includes today', () {
    final span = DateRanges.last30Days(now);
    expect(span.from, DateTime(2026, 11, 6));
  });

  test('spans compare by calendar day, not time of day', () {
    expect(
      DateSpan(DateTime(2026, 12, 5, 9), DateTime(2026, 12, 5, 18)),
      DateRanges.today(now),
    );
  });
}
