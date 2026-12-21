import 'dart:math';

import 'date_utils.dart';
import 'event_layout.dart';
import 'markday_event.dart';
import 'recurrence.dart';

/// Every block counts as at least this long, both when it's drawn and when the
/// columns are worked out, so a short event can't cover the next one. Events
/// without an end are this long too.
const Duration minBlockLength = Duration(minutes: 15);

const Duration _day = Duration(days: 1);

/// Roughly the narrowest column a title can be read and tapped in.
const double minColumnWidth = 28;

/// The strip beside the columns for a "+N" block.
const double moreBlockWidth = 18;

/// Whether [event] goes in the strip above the week view's hours, rather than
/// in the hours.
///
/// It does if it lasts 24 hours or more, from [MarkdayEvent.date] to
/// [MarkdayEvent.end]. That is counted on the clock, as the dates and times
/// show it, so daylight saving can't move an event between the two. Shorter
/// events stay in the hours, even when they go over midnight, like a talk from
/// 10 pm to 2 am. Events without an end, or with one that isn't after the
/// start, stay in the hours too.
///
/// This is the one place that decides. All-day events can join the strip by
/// returning true here as well.
bool showsInAllDayStrip(MarkdayEvent event) {
  if (event.isDeadline) return false;
  final end = event.end;
  if (end == null || !end.isAfter(event.date)) return false;
  final length = Duration(days: dayNumber(end) - dayNumber(event.date)) +
      timeOfDay(end) -
      timeOfDay(event.date);
  return length >= _day;
}

/// When the occurrence of [event] that starts at [start] ends, or null if the
/// event has no end, or one that isn't after its start.
///
/// It's as many days and as late on the clock after [start] as
/// [MarkdayEvent.end] is after [MarkdayEvent.date].
DateTime? occurrenceEnd(MarkdayEvent event, DateTime start) {
  if (event.isDeadline) return null;
  final end = event.end;
  if (end == null || !end.isAfter(event.date)) return null;
  return atTimeOf(
    end,
    dayFromNumber(dayNumber(start) + dayNumber(end) - dayNumber(event.date)),
  );
}

/// Lays out the strip above the hours for the week that starts on
/// [weekStart], with the bar layout of the month grid: every occurrence is one
/// bar that keeps its line across the week.
///
/// Give it the events that [showsInAllDayStrip] picks. An event that is on
/// one day only gets a bar on that day.
WeekBarLayout allDayStripLayout(
  List<MarkdayEvent> events,
  DateTime weekStart,
) {
  final firstDay = dayNumber(weekStart);
  final occurrences = <MultiDayOccurrence>[];
  for (final (i, event) in events.indexed) {
    final extraDays = eventSpanDays(event.date, event.end) - 1;
    for (final start in occurrencesBetween(
      event,
      dayFromNumber(firstDay - extraDays),
      dayFromNumber(firstDay + 6),
    )) {
      occurrences.add(MultiDayOccurrence(
        event: event,
        start: start,
        startDay: dayNumber(start),
        endDay: dayNumber(start) + extraDays,
        order: i,
      ));
    }
  }
  return layoutWeekBars(occurrences, firstDay);
}

/// The part of one occurrence of an event that falls on one day.
class WeekSegment {
  const WeekSegment({
    required this.event,
    required this.occurrenceStart,
    required this.occurrenceEnd,
    required this.day,
    required this.start,
    required this.end,
    required this.continuesFromPrevious,
    required this.continuesToNext,
  });

  final MarkdayEvent event;
  final DateTime occurrenceStart;

  /// Null if the event has no end, or one that isn't after its start.
  final DateTime? occurrenceEnd;

  /// 0 for the first day of the week to 6 for the last.
  final int day;

  /// From midnight, and at least [minBlockLength] apart.
  final Duration start;
  final Duration end;

  final bool continuesFromPrevious;
  final bool continuesToNext;
}

/// Where a [WeekSegment] goes across its day.
class WeekBlock {
  const WeekBlock({
    required this.segment,
    required this.left,
    required this.width,
  });

  final WeekSegment segment;

  /// From the start of the day, which is its right side in a right-to-left
  /// language.
  final double left;
  final double width;
}

/// Stands for the segments there was no room for.
class MoreBlock {
  const MoreBlock({
    required this.hidden,
    required this.start,
    required this.end,
    required this.left,
    required this.width,
  });

  final List<WeekSegment> hidden;
  final Duration start;
  final Duration end;
  final double left;
  final double width;
}

class DayLayout {
  const DayLayout({required this.blocks, required this.more});

  final List<WeekBlock> blocks;
  final List<MoreBlock> more;
}

/// Cuts the events of the week that starts on [weekStart], whichever day that
/// is, into one segment per day, in a list for each day.
///
/// The week view gives it only the events that stay in the hours, as
/// [showsInAllDayStrip] decides.
///
/// Uses the date and time each event shows, like the month grid, so daylight
/// saving can't move anything.
List<List<WeekSegment>> weekSegments(
  List<MarkdayEvent> events,
  DateTime weekStart,
) {
  final days = List.generate(7, (_) => <WeekSegment>[]);
  final firstDay = dayNumber(weekStart);
  final lastDay = firstDay + 6;

  for (final event in events) {
    final eventEnd = event.isDeadline ? null : event.end;
    final end =
        eventEnd != null && eventEnd.isAfter(event.date) ? eventEnd : null;
    final extraDays = eventSpanDays(event.date, end) - 1;

    for (final occurrence in occurrencesBetween(
      event,
      dayFromNumber(firstDay - extraDays),
      dayFromNumber(lastDay),
    )) {
      final startDay = dayNumber(occurrence);
      final endDay = startDay + extraDays;
      final ends = occurrenceEnd(event, occurrence);

      for (var day = max(startDay, firstDay);
          day <= min(endDay, lastDay);
          day++) {
        final from = day == startDay ? timeOfDay(occurrence) : Duration.zero;
        final Duration to;
        if (ends == null) {
          to = from;
        } else if (dayNumber(ends) > day) {
          to = _day;
        } else {
          to = timeOfDay(ends);
        }
        final (start, stop) = _atLeastMinLength(from, to);
        days[day - firstDay].add(WeekSegment(
          event: event,
          occurrenceStart: occurrence,
          occurrenceEnd: ends,
          day: day - firstDay,
          start: start,
          end: stop,
          continuesFromPrevious: day > startDay,
          continuesToNext: day < endDay,
        ));
      }
    }
  }

  for (final segments in days) {
    _sortSegments(segments);
  }
  return days;
}

/// Stretches a short segment to [minBlockLength]. One just before midnight
/// grows upwards, so that it stays on its own day.
(Duration, Duration) _atLeastMinLength(Duration from, Duration to) {
  if (to - from >= minBlockLength) return (from, to);
  final end = from + minBlockLength;
  return end <= _day ? (from, end) : (_day - minBlockLength, _day);
}

/// Earliest first, and the longer one first if they start together. Otherwise
/// they stay in the order the app gave them.
void _sortSegments(List<WeekSegment> segments) {
  final order = {for (final (i, segment) in segments.indexed) segment: i};
  segments.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    final byEnd = b.end.compareTo(a.end);
    if (byEnd != 0) return byEnd;
    return order[a]!.compareTo(order[b]!);
  });
}

/// Places one day's [segments], as [weekSegments] sorted them, in a day that is
/// [width] wide.
///
/// Segments that overlap, directly or through others, form a cluster that
/// shares the width. No two blocks ever cover each other.
DayLayout layoutDay(List<WeekSegment> segments, double width) {
  final blocks = <WeekBlock>[];
  final more = <MoreBlock>[];

  var cluster = <WeekSegment>[];
  var clusterEnd = Duration.zero;
  for (final segment in segments) {
    if (segment.start >= clusterEnd) {
      _layoutCluster(cluster, width, blocks, more);
      cluster = [];
    }
    cluster.add(segment);
    if (segment.end > clusterEnd) clusterEnd = segment.end;
  }
  _layoutCluster(cluster, width, blocks, more);

  return DayLayout(blocks: blocks, more: more);
}

void _layoutCluster(
  List<WeekSegment> cluster,
  double width,
  List<WeekBlock> blocks,
  List<MoreBlock> more,
) {
  if (cluster.isEmpty) return;

  // Each segment goes in the first column that is free again by its start.
  final columnEnds = <Duration>[];
  final columns = <int>[];
  for (final segment in cluster) {
    var column = columnEnds.indexWhere((end) => end <= segment.start);
    if (column < 0) {
      column = columnEnds.length;
      columnEnds.add(segment.end);
    } else {
      columnEnds[column] = segment.end;
    }
    columns.add(column);
  }

  var visible = columnEnds.length;
  var columnsWidth = width;
  if (visible > 1 && visible * minColumnWidth > width) {
    // Show at least one, even if the day is too narrow for a full column.
    columnsWidth = max(width - moreBlockWidth, width / 2);
    visible = max(1, columnsWidth ~/ minColumnWidth);
  }

  final columnWidth = columnsWidth / visible;
  final hidden = <WeekSegment>[];
  for (final (i, segment) in cluster.indexed) {
    if (columns[i] >= visible) {
      hidden.add(segment);
      continue;
    }
    blocks.add(WeekBlock(
      segment: segment,
      left: columns[i] * columnWidth,
      width: columnWidth,
    ));
  }

  // Hidden segments that overlap share a "+N", placed at their own time.
  var group = <WeekSegment>[];
  var groupEnd = Duration.zero;
  void addMore() {
    if (group.isEmpty) return;
    more.add(MoreBlock(
      hidden: group,
      start: group.first.start,
      end: groupEnd,
      left: columnsWidth,
      width: width - columnsWidth,
    ));
  }

  for (final segment in hidden) {
    if (segment.start >= groupEnd) {
      addMore();
      group = [];
    }
    group.add(segment);
    if (segment.end > groupEnd) groupEnd = segment.end;
  }
  addMore();
}
