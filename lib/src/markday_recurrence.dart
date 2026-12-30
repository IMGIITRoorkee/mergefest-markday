import 'rrule.dart';

enum MarkdayFrequency { daily, weekly, monthly }

/// How an event repeats, following a subset of iCalendar's RRULE (RFC 5545).
///
/// The event's date is the start of the series and always its first
/// occurrence, even if it doesn't match the rest of the rule.
class MarkdayRecurrence {
  /// Throws an [ArgumentError] if a value is out of range, if [weekdays] or
  /// [monthDays] doesn't go with [frequency], or if both [until] and [count]
  /// are given.
  MarkdayRecurrence({
    required this.frequency,
    this.interval = 1,
    Set<int> weekdays = const {},
    Set<int> monthDays = const {},
    this.until,
    this.count,
    Set<DateTime> skipDates = const {},
    Map<DateTime, DateTime> rescheduled = const {},
    Map<DateTime, DateTime> additionalDates = const {},
    this.calendarStart,
    this.toLocalDateTime,
  })  : weekdays = Set.unmodifiable(weekdays),
        monthDays = Set.unmodifiable(monthDays),
        skipDates = Set.unmodifiable(skipDates),
        rescheduled = Map.unmodifiable(rescheduled),
        additionalDates = Map.unmodifiable(additionalDates) {
    if (interval < 1) {
      throw ArgumentError.value(interval, 'interval', 'must be at least 1');
    }
    if (weekdays.any((day) => day < 1 || day > 7)) {
      throw ArgumentError.value(weekdays, 'weekdays', 'must be 1 to 7');
    }
    if (monthDays.any((day) => day == 0 || day.abs() > 31)) {
      throw ArgumentError.value(
          monthDays, 'monthDays', 'must be 1 to 31 or -31 to -1');
    }
    if (weekdays.isNotEmpty && frequency != MarkdayFrequency.weekly) {
      throw ArgumentError.value(weekdays, 'weekdays', 'is for weekly only');
    }
    if (monthDays.isNotEmpty && frequency != MarkdayFrequency.monthly) {
      throw ArgumentError.value(monthDays, 'monthDays', 'is for monthly only');
    }
    final count = this.count;
    if (count != null && count < 1) {
      throw ArgumentError.value(count, 'count', 'must be at least 1');
    }
    if (count != null && until != null) {
      throw ArgumentError('Give until or count, not both');
    }
  }

  /// Parses an RRULE value such as `FREQ=WEEKLY;BYDAY=TU,TH;COUNT=10`.
  ///
  /// [start] is the date of the event the rule is for. An `UNTIL` with a time
  /// is an exact moment, so the last day depends on when occurrences start.
  ///
  /// Throws a [FormatException] if the rule is malformed or ends before
  /// [start], and an [UnsupportedError] if it uses a part of RRULE that
  /// markday doesn't support, such as `FREQ=YEARLY` or `BYDAY=1FR`.
  factory MarkdayRecurrence.fromRRule(String rule, {required DateTime start}) =>
      parseRRule(rule, start);

  final MarkdayFrequency frequency;

  /// Repeats every [interval] days, weeks (starting on Monday) or months.
  final int interval;

  /// The days of a weekly series, as [DateTime.monday] to [DateTime.sunday].
  /// Empty means the weekday of the event's date.
  final Set<int> weekdays;

  /// The days of a monthly series. Negative days count from the end of the
  /// month, so -1 is the last day. Months without a given day skip it.
  /// Empty means the day of the event's date.
  final Set<int> monthDays;

  /// The last day of the series, inclusive whatever the event's time.
  final DateTime? until;

  /// Original DTSTART before conversion to the device timezone.
  final DateTime? calendarStart;

  /// Converts an original calendar occurrence into device-local time.
  final DateTime Function(DateTime)? toLocalDateTime;

  /// How many times the event happens, counting any [skipDates].
  final int? count;

  /// Days on which the event doesn't happen; the time is ignored.
  final Set<DateTime> skipDates;

  /// Replacement starts keyed by the exact original start. The date, time
  /// and UTC or local setting must all match, or the key is ignored.
  ///
  /// [count], [until] and [skipDates] apply to the original schedule. A key
  /// that doesn't match a scheduled, unskipped start has no effect. A new
  /// start can fall outside the series or coincide with another occurrence.
  /// Remove the original key to restore that occurrence.
  final Map<DateTime, DateTime> rescheduled;

  /// Additional occurrences supplied by RDATE.
  ///
  /// Keys are dates in the original calendar timezone; values are their
  /// corresponding device-local dates.
  final Map<DateTime, DateTime> additionalDates;

  /// Giving [until] drops the current [count], and the other way round.
  MarkdayRecurrence copyWith({
    MarkdayFrequency? frequency,
    int? interval,
    Set<int>? weekdays,
    Set<int>? monthDays,
    DateTime? until,
    int? count,
    Set<DateTime>? skipDates,
    Map<DateTime, DateTime>? rescheduled,
    Map<DateTime, DateTime>? additionalDates,
    DateTime? calendarStart,
    DateTime Function(DateTime)? toLocalDateTime,
  }) {
    return MarkdayRecurrence(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      weekdays: weekdays ?? this.weekdays,
      monthDays: monthDays ?? this.monthDays,
      until: until ?? (count == null ? this.until : null),
      count: count ?? (until == null ? this.count : null),
      skipDates: skipDates ?? this.skipDates,
      rescheduled: rescheduled ?? this.rescheduled,
      additionalDates: additionalDates ?? this.additionalDates,
      calendarStart: calendarStart ?? this.calendarStart,
      toLocalDateTime: toLocalDateTime ?? this.toLocalDateTime,
    );
  }
}
