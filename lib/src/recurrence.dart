import 'dart:math';

import 'date_utils.dart';
import 'markday_event.dart';
import 'markday_recurrence.dart';

/// One instance of [event], identified by its [originalStart] even after a move.
class MarkdayOccurrence {
  const MarkdayOccurrence(this.event, this.originalStart, this.start);

  /// The original event supplied by the app.
  final MarkdayEvent event;
  final DateTime originalStart;

  /// The start after applying any reschedule.
  final DateTime start;

  /// The end at the new start, keeping the event's length on the clock.
  DateTime? get end => occurrenceEnd(event, start);
}

/// When [event] happens from [firstDay] to [lastDay], earliest first.
///
/// Both days are included in full; their times are ignored.
Iterable<DateTime> occurrencesBetween(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) {
  if (event.recurrence?.rescheduled.isNotEmpty != true) {
    return _scheduledStarts(event, firstDay, lastDay);
  }
  return occurrenceDetailsBetween(event, firstDay, lastDay).map((o) => o.start);
}

/// Like [occurrencesBetween], with the series and original start of each session.
Iterable<MarkdayOccurrence> occurrenceDetailsBetween(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) sync* {
  final moves = event.recurrence?.rescheduled ?? const {};
  final scheduled = _scheduledStarts(event, firstDay, lastDay);
  if (moves.isEmpty) {
    for (final start in scheduled) {
      yield MarkdayOccurrence(event, start, start);
    }
    return;
  }

  // Look up incoming moves by destination. Checking the original day against
  // the unmodified rule avoids expanding the gap between the two dates.
  final first = dayNumber(firstDay);
  final last = dayNumber(lastDay);
  final incoming = <MarkdayOccurrence>[];
  for (final entry in moves.entries) {
    final day = dayNumber(entry.value);
    if (day < first || day > last) continue;
    final source = entry.key;
    if (isScheduledStart(event, source)) {
      incoming.add(MarkdayOccurrence(event, source, entry.value));
    }
  }
  incoming.sort((a, b) {
    final order = a.start.compareTo(b.start);
    return order != 0 ? order : a.originalStart.compareTo(b.originalStart);
  });

  // Only the moved starts need sorting, even for a long running series.
  var next = 0;
  for (final start in scheduled) {
    if (moves.containsKey(start)) continue;
    while (next < incoming.length && !incoming[next].start.isAfter(start)) {
      yield incoming[next++];
    }
    yield MarkdayOccurrence(event, start, start);
  }
  yield* incoming.skip(next);
}

/// Includes sessions that began earlier and still cover [firstDay].
Iterable<MarkdayOccurrence> overlappingOccurrences(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) {
  final first = dayNumber(firstDay);
  var lookback = eventSpanDays(event.date, event.end) - 1;
  // Moving a session later in the day can push its end past midnight.
  if (event.end != null && event.recurrence?.rescheduled.isNotEmpty == true) {
    lookback++;
  }
  final from = dayFromNumber(first - lookback);
  return occurrenceDetailsBetween(event, from, lastDay)
      .where((o) => lastCoveredDayNumber(o.start, o.end) >= first);
}

/// The end of a regular session on [day], in the original end's time zone.
DateTime? scheduledEnd(MarkdayEvent event, DateTime day) {
  final end = event.end;
  if (end == null || !end.isAfter(event.date)) return null;
  final days = dayNumber(end) - dayNumber(event.date);
  return atTimeOf(end, dayFromNumber(dayNumber(day) + days));
}

DateTime? occurrenceEnd(MarkdayEvent event, DateTime start) {
  final end = scheduledEnd(event, start);
  if (end == null || event.recurrence?.rescheduled.isNotEmpty != true) {
    return end;
  }
  final shift = timeOfDay(start) - timeOfDay(event.date);
  if (shift == Duration.zero && start.isUtc == event.date.isUtc) return end;
  // Measure the original length on the series clock, then apply it on the
  // replacement's clock, even when the move switches between local and UTC.
  final seriesEnd = event.date.isUtc ? end.toUtc() : end.toLocal();
  final time = timeOfDay(seriesEnd) + shift;
  return (start.isUtc ? DateTime.utc : DateTime.new)(
    seriesEnd.year,
    seriesEnd.month,
    seriesEnd.day,
    0,
    0,
    0,
    0,
    time.inMicroseconds,
  );
}

/// Whether [start] exists before moves, after applying limits and skips.
bool isScheduledStart(MarkdayEvent event, DateTime start) =>
    _scheduledStarts(event, start, start).contains(start);

Iterable<DateTime> _scheduledStarts(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) sync* {
  final rule = event.recurrence;

  // Use the original calendar DTSTART when available.
  final start = rule?.calendarStart ?? event.date;
  final startDay = dayNumber(start);

  final first = dayNumber(firstDay);
  final last = dayNumber(lastDay);

  DateTime toLocal(DateTime date) => rule?.toLocalDateTime?.call(date) ?? date;

  if (rule == null) {
    if (startDay >= first - 1 && startDay <= last + 1) {
      final localStart = toLocal(start);
      final localDay = dayNumber(localStart);

      if (localDay >= first && localDay <= last) {
        yield localStart;
      }
    }
    return;
  }

  final until = rule.until;

  assert(
    until == null || dayNumber(until) >= startDay,
    'The recurrence of "${event.title}" ends before the event starts.',
  );

  // Generate a slightly wider range because timezone conversion
  // can shift an occurrence to an adjacent calendar day.
  final end = until == null ? last + 1 : min(last + 1, dayNumber(until));

  final count = rule.count;

  // EXDATE dates are compared in the original calendar context.
  final skipped = {
    for (final date in rule.skipDates) dayNumber(date),
  };

  final occurrences = <DateTime>{};

  // COUNT applies to RRULE occurrences, not additional RDATE dates.
  final from = count == null ? max(first - 1, startDay) : startDay;

  var seen = 0;

  for (final day in _seriesDays(rule, start, from, end)) {
    if (seen == count) break;

    seen++;

    if (day < first - 1 || skipped.contains(day)) continue;

    final calendarOccurrence = atTimeOf(start, dayFromNumber(day));
    final localOccurrence = toLocal(calendarOccurrence);
    final localDay = dayNumber(localOccurrence);

    if (localDay >= first && localDay <= last) {
      occurrences.add(localOccurrence);
    }
  }

  // Add RDATE occurrences without consuming the RRULE COUNT.
  for (final entry in rule.additionalDates.entries) {
    final calendarDate = entry.key;
    final localDate = entry.value;

    if (skipped.contains(dayNumber(calendarDate))) continue;

    final localDay = dayNumber(localDate);

    if (localDay >= first && localDay <= last) {
      occurrences.add(localDate);
    }
  }

  // Merge both sources chronologically and remove duplicates.
  final sorted = occurrences.toList()..sort();

  yield* sorted;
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
