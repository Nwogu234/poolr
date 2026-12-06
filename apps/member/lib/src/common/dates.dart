import 'package:intl/intl.dart';

/// Date wording used on the boards, in UK English.
abstract final class PoolrDates {
  static const _locale = 'en_GB';

  /// "October 2026".
  static String monthYear(DateTime d) => DateFormat('MMMM y', _locale).format(d);

  /// "March", or "March 2025" when it is not the reference year.
  static String month(DateTime d, {DateTime? relativeTo}) =>
      relativeTo == null || relativeTo.year == d.year ? DateFormat('MMMM', _locale).format(d) : monthYear(d);

  /// "3 Dec".
  static String dayMonthShort(DateTime d) => DateFormat('d MMM', _locale).format(d);

  /// True when both fall on the same calendar day.
  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// "14 October".
  static String dayMonth(DateTime d) => DateFormat('d MMMM', _locale).format(d);

  /// Whole calendar days from [now] until [then] ("closes in 6 days"), never negative.
  static int daysUntil(DateTime then, DateTime now) => DateTime.utc(
    then.year,
    then.month,
    then.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays.clamp(0, 9999);

  /// "3rd", "21st": English ordinals for small counts.
  static String ordinal(int n) {
    final teen = n % 100 >= 11 && n % 100 <= 13;
    final suffix = teen
        ? 'th'
        : switch (n % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$n$suffix';
  }
}
