import 'dart:math';

import 'date_utils.dart';
import 'markday_event.dart';
import 'recurrence.dart';

class MultiDayOccurrence {
  const MultiDayOccurrence({
    required this.event,
    required this.start,
    required this.startDay,
    required this.endDay,
    required this.order,
  });

  final MarkdayEvent event;
  final DateTime start;
  final int startDay;
  final int endDay;
  final int order;
}

class WeekBarSegment {
  const WeekBarSegment({
    required this.event,
    required this.occurrenceStart,
    required this.startCol,
    required this.endCol,
    required this.line,
    required this.continuesFromPrevious,
    required this.continuesToNext,
  });

  final MarkdayEvent event;
  final DateTime occurrenceStart;
  final int startCol;
  final int endCol;
  final int line;
  final bool continuesFromPrevious;
  final bool continuesToNext;

  /// How many columns of this segment fall before [today] in [week].
  ///
  /// Compares calendar days with [dayNumber], ignoring time of day and daylight
  /// saving. Assumes [week] has 7 ascending days matching columns 0..6.
  int pastColumnCount(List<DateTime> week, DateTime today) {
    if (week.length != 7 || startCol < 0 || endCol >= week.length) return 0;
    final todayNumber = dayNumber(today);
    var count = 0;
    for (var col = startCol; col <= endCol; col++) {
      if (dayNumber(week[col]) < todayNumber) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  /// Splits this segment at [splitCol] into a past part (`startCol..splitCol - 1`)
  /// and an active part (`splitCol..endCol`) joined seamlessly at the cut.
  (WeekBarSegment, WeekBarSegment) splitAt(int splitCol) {
    assert(
      splitCol > startCol && splitCol <= endCol,
      'splitCol ($splitCol) must be within ($startCol, $endCol]',
    );
    return (
      WeekBarSegment(
        event: event,
        occurrenceStart: occurrenceStart,
        startCol: startCol,
        endCol: splitCol - 1,
        line: line,
        continuesFromPrevious: continuesFromPrevious,
        continuesToNext: true,
      ),
      WeekBarSegment(
        event: event,
        occurrenceStart: occurrenceStart,
        startCol: splitCol,
        endCol: endCol,
        line: line,
        continuesFromPrevious: true,
        continuesToNext: continuesToNext,
      ),
    );
  }
}

class WeekBarLayout {
  const WeekBarLayout({
    required this.segments,
    required this.lineCount,
  });

  static const WeekBarLayout empty = WeekBarLayout(segments: [], lineCount: 0);

  final List<WeekBarSegment> segments;
  final int lineCount;

  List<int> overflowCounts(int maxLines) {
    final counts = List<int>.filled(7, 0);
    for (final segment in segments) {
      if (segment.line < maxLines) continue;
      for (var col = segment.startCol; col <= segment.endCol; col++) {
        counts[col]++;
      }
    }
    return counts;
  }
}

class GridEvents {
  const GridEvents({
    required this.singleDayEventsByDay,
    required this.allEventsByDay,
    required this.weekLayouts,
  });

  final Map<DateTime, List<MarkdayEvent>> singleDayEventsByDay;
  final Map<DateTime, List<MarkdayEvent>> allEventsByDay;
  final List<WeekBarLayout> weekLayouts;
}

class _WeekCandidate {
  const _WeekCandidate({
    required this.occurrence,
    required this.startCol,
    required this.endCol,
    required this.continuesFromPrevious,
    required this.continuesToNext,
  });

  final MultiDayOccurrence occurrence;
  final int startCol;
  final int endCol;
  final bool continuesFromPrevious;
  final bool continuesToNext;
}

WeekBarLayout layoutWeekBars(
  List<MultiDayOccurrence> occurrences,
  int weekStartDay,
) {
  final weekEndDay = weekStartDay + 6;
  final candidates = <_WeekCandidate>[];

  for (final occ in occurrences) {
    if (occ.endDay < weekStartDay || occ.startDay > weekEndDay) continue;
    final clippedStart = max(occ.startDay, weekStartDay);
    final clippedEnd = min(occ.endDay, weekEndDay);
    candidates.add(_WeekCandidate(
      occurrence: occ,
      startCol: clippedStart - weekStartDay,
      endCol: clippedEnd - weekStartDay,
      continuesFromPrevious: occ.startDay < weekStartDay,
      continuesToNext: occ.endDay > weekEndDay,
    ));
  }

  if (candidates.isEmpty) return WeekBarLayout.empty;

  candidates.sort((a, b) {
    final byStartCol = a.startCol.compareTo(b.startCol);
    if (byStartCol != 0) return byStartCol;
    final bySpan = (b.endCol - b.startCol).compareTo(a.endCol - a.startCol);
    if (bySpan != 0) return bySpan;
    final byStartDay = a.occurrence.startDay.compareTo(b.occurrence.startDay);
    if (byStartDay != 0) return byStartDay;
    final byTime = compareTimeOfDay(
      a.occurrence.start,
      b.occurrence.start,
    );
    if (byTime != 0) return byTime;
    return a.occurrence.order.compareTo(b.occurrence.order);
  });

  final lineEndCols = <int>[];
  final segments = <WeekBarSegment>[];

  for (final candidate in candidates) {
    var assignedLine = -1;
    for (var line = 0; line < lineEndCols.length; line++) {
      if (lineEndCols[line] < candidate.startCol) {
        assignedLine = line;
        lineEndCols[line] = candidate.endCol;
        break;
      }
    }
    if (assignedLine == -1) {
      assignedLine = lineEndCols.length;
      lineEndCols.add(candidate.endCol);
    }

    segments.add(WeekBarSegment(
      event: candidate.occurrence.event,
      occurrenceStart: candidate.occurrence.start,
      startCol: candidate.startCol,
      endCol: candidate.endCol,
      line: assignedLine,
      continuesFromPrevious: candidate.continuesFromPrevious,
      continuesToNext: candidate.continuesToNext,
    ));
  }

  return WeekBarLayout(
    segments: List<WeekBarSegment>.unmodifiable(segments),
    lineCount: lineEndCols.length,
  );
}

GridEvents buildGridEvents(
  List<MarkdayEvent> events,
  List<DateTime> gridDays,
) {
  if (gridDays.isEmpty) {
    return const GridEvents(
      singleDayEventsByDay: {},
      allEventsByDay: {},
      weekLayouts: [],
    );
  }

  final firstGridDay = dayNumber(gridDays.first);
  final lastGridDay = dayNumber(gridDays.last);
  final singleDayEventsByDay = <DateTime, List<MarkdayEvent>>{};
  final allEventsByDay = <DateTime, List<MarkdayEvent>>{};
  final multiDayOccurrences = <MultiDayOccurrence>[];

  for (var i = 0; i < events.length; i++) {
    final event = events[i];
    final extraDays = eventSpanDays(event.date, event.end) - 1;
    final queryFirst = extraDays > 0
        ? dayFromNumber(firstGridDay - extraDays)
        : gridDays.first;

    for (final occurrence
        in occurrencesBetween(event, queryFirst, gridDays.last)) {
      final occStartDay = dayNumber(occurrence);
      final occEndDay = occStartDay + extraDays;
      if (occEndDay < firstGridDay || occStartDay > lastGridDay) continue;

      final fromDay = max(firstGridDay, occStartDay);
      final toDay = min(lastGridDay, occEndDay);
      for (var d = fromDay; d <= toDay; d++) {
        final dayKey = dateOnly(dayFromNumber(d));
        final dayList = allEventsByDay.putIfAbsent(dayKey, () => []);
        if (extraDays == 0 || !dayList.contains(event)) {
          dayList.add(event);
        }
        if (extraDays == 0) {
          singleDayEventsByDay.putIfAbsent(dayKey, () => []).add(event);
        }
      }

      if (extraDays > 0) {
        multiDayOccurrences.add(MultiDayOccurrence(
          event: event,
          start: occurrence,
          startDay: occStartDay,
          endDay: occEndDay,
          order: i,
        ));
      }
    }
  }

  final weekLayouts = <WeekBarLayout>[
    for (var i = 0; i < gridDays.length; i += 7)
      layoutWeekBars(multiDayOccurrences, dayNumber(gridDays[i])),
  ];

  return GridEvents(
    singleDayEventsByDay: singleDayEventsByDay,
    allEventsByDay: allEventsByDay,
    weekLayouts: weekLayouts,
  );
}

/// Whether [event] covers [day].
///
/// The time of day is ignored for both [day] and the event's dates.
/// An [MarkdayEvent.end] at exact midnight (`00:00:00.000`) is excluded
/// from that day, and an end before [MarkdayEvent.date] falls back to a
/// single-day event.
bool eventCoversDay(MarkdayEvent event, DateTime day) {
  final targetDay = dayNumber(day);
  final extraDays = eventSpanDays(event.date, event.end) - 1;
  final queryFirst = extraDays > 0 ? dayFromNumber(targetDay - extraDays) : day;
  for (final occurrence in occurrencesBetween(event, queryFirst, day)) {
    final occStartDay = dayNumber(occurrence);
    if (occStartDay <= targetDay && occStartDay + extraDays >= targetDay) {
      return true;
    }
  }
  return false;
}
