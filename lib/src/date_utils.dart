import 'dart:math';

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime firstOfMonth(DateTime date) => DateTime(date.year, date.month);

DateTime addMonths(DateTime month, int months) =>
    DateTime(month.year, month.month + months);

/// Every day in the grid for [month], as full weeks that start on
/// [firstDayOfWeek] ([DateTime.monday] to [DateTime.sunday]), including the
/// days from the months before and after that fill them.
List<DateTime> monthGridDays(
  DateTime month, {
  int firstDayOfWeek = DateTime.monday,
}) {
  final first = firstOfMonth(month);
  // Day 0 of the next month is the last day of this one.
  final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
  final leadingDays = (first.weekday - firstDayOfWeek) % 7;
  final weeks = ((leadingDays + daysInMonth) / 7).ceil();

  // Build each day from its year, month and day rather than adding
  // Duration(days: 1), which skips or repeats a day around daylight saving.
  return List.generate(
    weeks * 7,
    (i) => DateTime(first.year, first.month, 1 - leadingDays + i),
  );
}

/// Days since 1 January 1970. Counted in UTC, where every day has 24 hours.
int dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The inverse of [dayNumber], as midnight in UTC.
DateTime dayFromNumber(int number) => DateTime.utc(1970, 1, 1 + number);

/// [day] at the time of day of [time], in the same zone as [time].
DateTime atTimeOf(DateTime time, DateTime day) =>
    (time.isUtc ? DateTime.utc : DateTime.new)(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
      time.second,
      time.millisecond,
      time.microsecond,
    );

/// Orders by time of day, ignoring the date.
int compareTimeOfDay(DateTime a, DateTime b) =>
    timeOfDay(a).compareTo(timeOfDay(b));

/// How far into its day [date] is on the clock, whatever daylight saving does.
Duration timeOfDay(DateTime date) => Duration(
      hours: date.hour,
      minutes: date.minute,
      seconds: date.second,
      milliseconds: date.millisecond,
      microseconds: date.microsecond,
    );

bool isMidnight(DateTime date) =>
    date.hour == 0 &&
    date.minute == 0 &&
    date.second == 0 &&
    date.millisecond == 0 &&
    date.microsecond == 0;

int lastCoveredDayNumber(DateTime start, DateTime? end) {
  final startDay = dayNumber(start);
  if (end == null || !end.isAfter(start)) return startDay;
  final endDay = dayNumber(end);
  final lastDay = isMidnight(end) ? endDay - 1 : endDay;
  return max(startDay, lastDay);
}

int eventSpanDays(DateTime start, DateTime? end) =>
    lastCoveredDayNumber(start, end) - dayNumber(start) + 1;

/// The day after the last day that an event from [start] to [end] covers, as
/// midnight in UTC. Calendars write a range of dates without its last day, so
/// this is what an all-day event's end is exported as. It follows the same
/// rules as the bars: [end] counts on the day it is written, and an end at
/// midnight finishes at the close of the day before.
DateTime dayAfterLastCovered(DateTime start, DateTime? end) =>
    dayFromNumber(lastCoveredDayNumber(start, end) + 1);
