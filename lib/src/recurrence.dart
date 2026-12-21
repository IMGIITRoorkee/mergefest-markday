import 'dart:math';

import 'date_utils.dart';
import 'markday_event.dart';
import 'markday_recurrence.dart';

/// When [event] happens from [firstDay] to [lastDay], earliest first.
///
/// Both days are included in full; their times are ignored.
Iterable<DateTime> occurrencesBetween(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) sync* {
  final start = event.date;
  final startDay = dayNumber(start);
  final first = dayNumber(firstDay);
  final last = dayNumber(lastDay);

  final rule = event.recurrence;
  if (rule == null) {
    if (startDay >= first && startDay <= last) yield start;
    return;
  }

  final until = rule.until;
  assert(
    until == null || dayNumber(until) >= startDay,
    'The recurrence of "${event.title}" ends before the event starts.',
  );
  final end = until == null ? last : min(last, dayNumber(until));
  final count = rule.count;
  final skipped = {for (final date in rule.skipDates) dayNumber(date)};

  // Only a count needs the occurrences before the first day.
  final from = count == null ? max(first, startDay) : startDay;
  var seen = 0;
  for (final day in _seriesDays(rule, start, from, end)) {
    if (seen == count) return;
    seen++;
    if (day >= first && !skipped.contains(day)) {
      yield atTimeOf(start, dayFromNumber(day));
    }
  }
}

/// The first day matching the pattern, before exclusions. Unlike markday,
/// iCalendar needs a DTSTART that fits the rule.
DateTime? firstRuleDate(DateTime start, MarkdayRecurrence rule) {
  final first = dayNumber(start);
  final end = dayNumber(rule.until ?? DateTime.utc(9999, 12, 31));
  // The Gregorian calendar repeats every 400 years. After a full cycle
  // of monthly periods even an impossible rule (e.g. Feb 30) must stop.
  final periods = rule.frequency == MarkdayFrequency.monthly ? 4800 : 2;
  for (var i = 0; i < periods; i++) {
    final (begin, days) = _period(rule, start, i);
    if (begin > end) break;
    for (final day in days) {
      if (day < first) continue;
      if (day > end || (day != first && rule.count == 1)) return null;
      return dayFromNumber(day);
    }
  }
  return null;
}

/// The day numbers of the series from [from] to [end], before skipping any.
Iterable<int> _seriesDays(
  MarkdayRecurrence rule,
  DateTime start,
  int from,
  int end,
) sync* {
  final startDay = dayNumber(start);
  if (startDay >= from && startDay <= end) yield startDay;

  // A period is a day, week or month that the interval lands on. Stopping at
  // the end of the range also ends rules that never match, such as the 30th
  // of every February.
  for (var i = _periodAt(rule, start, from);; i++) {
    final (periodStart, days) = _period(rule, start, i);
    if (periodStart > end) return;
    for (final day in days) {
      if (day > startDay && day >= from && day <= end) yield day;
    }
  }
}

/// The last period that starts on or before [day], which isn't before [start].
int _periodAt(MarkdayRecurrence rule, DateTime start, int day) {
  switch (rule.frequency) {
    case MarkdayFrequency.daily:
      return (day - dayNumber(start)) ~/ rule.interval;
    case MarkdayFrequency.weekly:
      return (day - _mondayOf(start)) ~/ (7 * rule.interval);
    case MarkdayFrequency.monthly:
      final date = dayFromNumber(day);
      final months = (date.year - start.year) * 12 + date.month - start.month;
      return months ~/ rule.interval;
  }
}

/// The first day of period [i] and the days in it that match, in order.
(int, List<int>) _period(MarkdayRecurrence rule, DateTime start, int i) {
  switch (rule.frequency) {
    case MarkdayFrequency.daily:
      final day = dayNumber(start) + i * rule.interval;
      return (day, [day]);

    case MarkdayFrequency.weekly:
      final monday = _mondayOf(start) + i * 7 * rule.interval;
      final weekdays = rule.weekdays.isEmpty ? {start.weekday} : rule.weekdays;
      return (
        monday,
        [for (final weekday in weekdays) monday + weekday - 1]..sort(),
      );

    case MarkdayFrequency.monthly:
      final month = DateTime.utc(start.year, start.month + i * rule.interval);
      final length = DateTime.utc(month.year, month.month + 1, 0).day;
      final monthDays = rule.monthDays.isEmpty ? {start.day} : rule.monthDays;
      // A set, as the 31st and the last day can be the same day.
      final days = {
        for (final day in monthDays) day > 0 ? day : length + 1 + day,
      }.where((day) => day >= 1 && day <= length).toList()
        ..sort();
      final first = dayNumber(month);
      return (first, [for (final day in days) first + day - 1]);
  }
}

int _mondayOf(DateTime date) => dayNumber(date) - (date.weekday - 1);
