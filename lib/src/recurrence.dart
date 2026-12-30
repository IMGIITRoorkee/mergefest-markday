import 'dart:math';

import 'date_utils.dart';
import 'event_clock.dart';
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
/// Both days are included in full; their times are ignored. The days and times
/// returned are on the clock of the device's time zone, so an event in UTC is
/// returned at its local time, as [MarkdayEvent.date] explains.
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
    final isMoved = moves.keys.any(
      (original) => event.date.isUtc
          ? original.isAtSameMomentAs(start)
          : original == start,
    );
    if (isMoved) continue;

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
  if (event.recurrence == null) {
    final start = event.shownDate;
    final end = event.shownEnd;
    if (end == null || !end.isAfter(start)) return null;
    final days = dayNumber(end) - dayNumber(start);
    return atTimeOf(end, dayFromNumber(dayNumber(day) + days));
  }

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
bool isScheduledStart(MarkdayEvent event, DateTime start) {
  final rule = event.recurrence;
  if (rule == null) {
    return event.shownDate == start;
  }

  if (event.date.isUtc) {
    final day = dayNumber(start.toUtc());
    return _seriesOccurrences(event, rule, day - 1, day + 1)
        .any((occurrence) => occurrence.isAtSameMomentAs(start));
  }

  return _scheduledStarts(event, start, start).contains(start);
}

Iterable<DateTime> _scheduledStarts(
  MarkdayEvent event,
  DateTime firstDay,
  DateTime lastDay,
) sync* {
  final first = dayNumber(firstDay);
  final last = dayNumber(lastDay);

  final rule = event.recurrence;
  if (rule == null) {
    final shown = event.shownDate;
    final day = dayNumber(shown);
    if (day >= first && day <= last) yield shown;
    return;
  }

  if (!event.date.isUtc) {
    yield* _seriesOccurrences(event, rule, first, last);
    return;
  }

  // A series in UTC is worked out on UTC's clock, where its rule is written,
  // and each occurrence is then moved to the local clock. That keeps a weekly
  // event on the right weekday, and at the right time on both sides of daylight
  // saving. An occurrence can land a day either side of its UTC day, so the
  // days around the range are worked out too.
  for (final occurrence
      in _seriesOccurrences(event, rule, first - 1, last + 1)) {
    final shown = viewerTime(occurrence);
    final day = dayNumber(shown);
    if (day >= first && day <= last) yield shown;
  }
}

/// The occurrences of a repeating [event] from day number [first] to [last],
/// on the clock of [MarkdayEvent.date].
Iterable<DateTime> _seriesOccurrences(
  MarkdayEvent event,
  MarkdayRecurrence rule,
  int first,
  int last,
) sync* {
  final start = event.date;
  final startDay = dayNumber(start);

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
