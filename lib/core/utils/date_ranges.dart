/// A from-to pair of calendar days, both included.
class DateSpan {
  const DateSpan(this.from, this.to);

  final DateTime from;
  final DateTime to;

  @override
  bool operator ==(Object other) =>
      other is DateSpan && _sameDay(from, other.from) && _sameDay(to, other.to);

  @override
  int get hashCode => Object.hash(from.year, from.month, from.day, to.year, to.month, to.day);
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The ready-made ranges offered as quick filters.
abstract final class DateRanges {
  static DateTime _day(DateTime now) => DateTime(now.year, now.month, now.day);

  static DateSpan today([DateTime? now]) {
    final d = _day(now ?? DateTime.now());
    return DateSpan(d, d);
  }

  /// Monday up to today.
  static DateSpan thisWeek([DateTime? now]) {
    final d = _day(now ?? DateTime.now());
    return DateSpan(d.subtract(Duration(days: d.weekday - 1)), d);
  }

  static DateSpan thisMonth([DateTime? now]) {
    final d = _day(now ?? DateTime.now());
    return DateSpan(DateTime(d.year, d.month), d);
  }

  static DateSpan last30Days([DateTime? now]) {
    final d = _day(now ?? DateTime.now());
    return DateSpan(d.subtract(const Duration(days: 29)), d);
  }
}
