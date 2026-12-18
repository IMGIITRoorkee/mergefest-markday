import 'dart:math';

import 'date_utils.dart';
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
    final eventEnd = event.end;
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
      final occurrenceEnd = end == null
          ? null
          : atTimeOf(
              end,
              dayFromNumber(startDay + dayNumber(end) - dayNumber(event.date)),
            );

      for (var day = max(startDay, firstDay);
          day <= min(endDay, lastDay);
          day++) {
        final from = day == startDay ? timeOfDay(occurrence) : Duration.zero;
        final Duration to;
        if (occurrenceEnd == null) {
          to = from;
        } else if (dayNumber(occurrenceEnd) > day) {
          to = _day;
        } else {
          to = timeOfDay(occurrenceEnd);
        }
        final (start, stop) = _atLeastMinLength(from, to);
        days[day - firstDay].add(WeekSegment(
          event: event,
          occurrenceStart: occurrence,
          occurrenceEnd: occurrenceEnd,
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
