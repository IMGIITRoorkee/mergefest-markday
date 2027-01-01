import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/date_utils.dart';
import 'package:markday/src/event_layout.dart';

void main() {
  group('eventSpanDays and lastCoveredDayNumber', () {
    test('treats null end and same-day end as a single day', () {
      final start = DateTime(2026, 12, 10, 9);
      expect(eventSpanDays(start, null), 1);
      expect(eventSpanDays(start, DateTime(2026, 12, 10, 17)), 1);
      expect(lastCoveredDayNumber(start, null), dayNumber(start));
    });

    test('does not count exact midnight end on the next day', () {
      final start = DateTime(2026, 12, 10, 9);
      final midnightNext = DateTime(2026, 12, 11, 0, 0, 0);
      expect(eventSpanDays(start, midnightNext), 1);
      expect(lastCoveredDayNumber(start, midnightNext), dayNumber(start));

      final fullDayStart = DateTime(2026, 12, 10, 0, 0, 0);
      expect(eventSpanDays(fullDayStart, midnightNext), 1);

      final threeDaysAtMidnight = DateTime(2026, 12, 13, 0, 0, 0);
      expect(eventSpanDays(start, threeDaysAtMidnight), 3);
      expect(
        lastCoveredDayNumber(start, threeDaysAtMidnight),
        dayNumber(DateTime(2026, 12, 12)),
      );
    });

    test('counts any non-midnight time after midnight on the next day', () {
      final start = DateTime(2026, 12, 10, 9);
      expect(eventSpanDays(start, DateTime(2026, 12, 11, 0, 0, 1)), 2);
      expect(eventSpanDays(start, DateTime(2026, 12, 11, 0, 0, 0, 1)), 2);
    });

    test('clamps an end before start to a single day on start', () {
      final start = DateTime(2026, 12, 10, 9);
      final earlierDay = DateTime(2026, 12, 8, 17);
      final earlierSameDay = DateTime(2026, 12, 10, 8);
      expect(eventSpanDays(start, earlierDay), 1);
      expect(lastCoveredDayNumber(start, earlierDay), dayNumber(start));
      expect(eventSpanDays(start, earlierSameDay), 1);
      expect(eventSpanDays(start, start), 1);
    });
  });

  group('layoutWeekBars', () {
    test(
        'keeps overlapping bars on stable separate lines and reuses freed lines',
        () {
      final weekStart = dayNumber(DateTime(2026, 12, 7));
      MultiDayOccurrence makeOcc(
          String title, int startDay, int endDay, int order) {
        final s = DateTime(2026, 12, startDay, 9);
        final e = DateTime(2026, 12, endDay, 18);
        return MultiDayOccurrence(
          event: MarkdayEvent(title: title, date: s, end: e),
          start: s,
          startDay: dayNumber(s),
          endDay: dayNumber(e),
          order: order,
        );
      }

      final layout = layoutWeekBars([
        makeOcc('A', 7, 10, 0),
        makeOcc('B', 7, 8, 1),
        makeOcc('C', 8, 11, 2),
        makeOcc('D', 10, 13, 3),
      ], weekStart);

      expect(layout.lineCount, 3);
      final byTitle = {for (final s in layout.segments) s.event.title: s};

      expect(byTitle['A']!.line, 0);
      expect(byTitle['A']!.startCol, 0);
      expect(byTitle['A']!.endCol, 3);

      expect(byTitle['B']!.line, 1);
      expect(byTitle['B']!.startCol, 0);
      expect(byTitle['B']!.endCol, 1);

      expect(byTitle['C']!.line, 2);
      expect(byTitle['C']!.startCol, 1);
      expect(byTitle['C']!.endCol, 4);

      expect(byTitle['D']!.line, 1);
      expect(byTitle['D']!.startCol, 3);
      expect(byTitle['D']!.endCol, 6);
    });

    test('marks week-wrapping flags and counts overflow per column', () {
      final weekStart = dayNumber(DateTime(2026, 12, 7));
      final occurrences = [
        for (var i = 0; i < 5; i++)
          MultiDayOccurrence(
            event: MarkdayEvent(
              title: 'Event $i',
              date: DateTime(2026, 12, 5),
              end: DateTime(2026, 12, 15),
            ),
            start: DateTime(2026, 12, 5),
            startDay: dayNumber(DateTime(2026, 12, 5)),
            endDay: dayNumber(DateTime(2026, 12, 15)),
            order: i,
          ),
      ];

      final layout = layoutWeekBars(occurrences, weekStart);
      expect(layout.lineCount, 5);
      for (final seg in layout.segments) {
        expect(seg.startCol, 0);
        expect(seg.endCol, 6);
        expect(seg.continuesFromPrevious, isTrue);
        expect(seg.continuesToNext, isTrue);
      }
      expect(layout.overflowCounts(3), [2, 2, 2, 2, 2, 2, 2]);
    });
  });

  group('buildGridEvents', () {
    test('handles events crossing grid edges, months, and recurring spans', () {
      final days = monthGridDays(DateTime(2026, 12));
      final beforeGrid = MarkdayEvent(
        title: 'Carry-in',
        date: DateTime(2026, 11, 28, 9),
        end: DateTime(2026, 12, 2, 17),
      );
      final crossMonth = MarkdayEvent(
        title: 'New Year Fest',
        date: DateTime(2026, 12, 30, 9),
        end: DateTime(2027, 1, 2, 18),
      );
      final singleDay = MarkdayEvent(
        title: 'Quiz',
        date: DateTime(2026, 12, 1, 10),
        end: DateTime(2026, 12, 2, 0, 0),
      );
      final recurringSpan = MarkdayEvent(
        title: 'Sprint',
        date: DateTime(2026, 12, 12, 9),
        end: DateTime(2026, 12, 14, 18),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
        ),
      );

      final grid = buildGridEvents(
        [beforeGrid, crossMonth, singleDay, recurringSpan],
        days,
      );

      expect(grid.singleDayEventsByDay[DateTime(2026, 12, 1)], [singleDay]);
      expect(grid.singleDayEventsByDay[DateTime(2026, 12, 2)], isNull);
      expect(grid.singleDayEventsByDay[DateTime(2026, 11, 30)], isNull);

      expect(
        grid.allEventsByDay[DateTime(2026, 11, 30)],
        [beforeGrid],
      );
      expect(
        grid.allEventsByDay[DateTime(2026, 12, 1)],
        [beforeGrid, singleDay],
      );
      expect(
        grid.allEventsByDay[DateTime(2027, 1, 2)],
        [crossMonth],
      );

      expect(
          grid.weekLayouts.first.segments.single.continuesFromPrevious, isTrue);
      expect(grid.weekLayouts.first.segments.single.continuesToNext, isFalse);
      expect(grid.weekLayouts.first.segments.single.startCol, 0);
      expect(grid.weekLayouts.first.segments.single.endCol, 2);

      expect(grid.weekLayouts.last.segments.single.startCol, 2);
      expect(grid.weekLayouts.last.segments.single.endCol, 5);
      expect(
          grid.weekLayouts.last.segments.single.continuesFromPrevious, isFalse);
      expect(grid.weekLayouts.last.segments.single.continuesToNext, isFalse);

      expect(
        grid.allEventsByDay[DateTime(2026, 12, 13)],
        [recurringSpan],
      );
      expect(
        grid.allEventsByDay[DateTime(2026, 12, 21)],
        [recurringSpan],
      );
    });
  });

  group('eventCoversDay', () {
    test('checks single-day, multi-day, midnight, invalid end, and recurrence',
        () {
      final single = MarkdayEvent(
        title: 'OA',
        date: DateTime(2026, 12, 10, 18),
      );
      expect(eventCoversDay(single, DateTime(2026, 12, 10, 9)), isTrue);
      expect(eventCoversDay(single, DateTime(2026, 12, 11)), isFalse);

      final midnight = MarkdayEvent(
        title: 'Midnight',
        date: DateTime(2026, 12, 10, 20),
        end: DateTime(2026, 12, 11, 0, 0),
      );
      expect(eventCoversDay(midnight, DateTime(2026, 12, 10)), isTrue);
      expect(eventCoversDay(midnight, DateTime(2026, 12, 11)), isFalse);

      final invalidEnd = MarkdayEvent(
        title: 'Clamped',
        date: DateTime(2026, 12, 15, 10),
        end: DateTime(2026, 12, 13, 10),
      );
      expect(eventCoversDay(invalidEnd, DateTime(2026, 12, 14)), isFalse);
      expect(eventCoversDay(invalidEnd, DateTime(2026, 12, 15)), isTrue);

      final recurring = MarkdayEvent(
        title: 'Sprint',
        date: DateTime(2026, 12, 12, 9),
        end: DateTime(2026, 12, 14, 18),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
        ),
      );
      expect(eventCoversDay(recurring, DateTime(2026, 12, 13)), isTrue);
      expect(eventCoversDay(recurring, DateTime(2026, 12, 20)), isTrue);
      expect(eventCoversDay(recurring, DateTime(2026, 12, 21)), isTrue);
      expect(eventCoversDay(recurring, DateTime(2026, 12, 22)), isFalse);
    });
  });

  group('WeekBarSegment pastColumnCount and splitAt', () {
    final week = [
      for (var i = 0; i < 7; i++) DateTime(2026, 12, 7 + i),
    ];
    final event = MarkdayEvent(
      title: 'Hiring drive',
      date: DateTime(2026, 12, 8, 9),
      end: DateTime(2026, 12, 12, 18),
    );

    WeekBarSegment segment({
      int startCol = 1,
      int endCol = 5,
      bool continuesFromPrevious = false,
      bool continuesToNext = false,
    }) =>
        WeekBarSegment(
          event: event,
          occurrenceStart: event.date,
          startCol: startCol,
          endCol: endCol,
          line: 1,
          continuesFromPrevious: continuesFromPrevious,
          continuesToNext: continuesToNext,
        );

    test('counts past columns for past, crossing, and future segments', () {
      final seg = segment();

      // Today before segment start -> 0 past columns.
      expect(seg.pastColumnCount(week, DateTime(2026, 12, 7)), 0);
      // Today on segment start -> 0 past columns.
      expect(seg.pastColumnCount(week, DateTime(2026, 12, 8)), 0);
      // Today inside segment (10 Dec = col 3) -> cols 1 and 2 are past.
      expect(seg.pastColumnCount(week, DateTime(2026, 12, 10, 23, 59)), 2);
      // Today on segment end (12 Dec = col 5) -> cols 1..4 are past.
      expect(seg.pastColumnCount(week, DateTime(2026, 12, 12)), 4);
      // Today after segment end -> all 5 columns are past.
      expect(seg.pastColumnCount(week, DateTime(2026, 12, 13)), 5);
    });

    test('ignores time of day and UTC vs local date zones', () {
      final seg = segment();
      expect(seg.pastColumnCount(week, DateTime.utc(2026, 12, 10, 0, 1)), 2);
      final utcWeek = [
        for (var i = 0; i < 7; i++) DateTime.utc(2026, 12, 7 + i, 15),
      ];
      expect(seg.pastColumnCount(utcWeek, DateTime(2026, 12, 10, 2)), 2);
    });

    test('works when week starts on a non-Monday day', () {
      // Wednesday 9 Dec .. Tuesday 15 Dec
      final wedWeek = [
        for (var i = 0; i < 7; i++) DateTime(2026, 12, 9 + i),
      ];
      final seg = segment(startCol: 0, endCol: 4);
      // Today is Friday 11 Dec (col 2) -> cols 0 and 1 are past.
      expect(seg.pastColumnCount(wedWeek, DateTime(2026, 12, 11)), 2);
    });

    test('returns 0 for empty or out-of-range inputs', () {
      final seg = segment();
      expect(seg.pastColumnCount(const [], DateTime(2026, 12, 20)), 0);
      expect(
        segment(startCol: -1).pastColumnCount(week, DateTime(2026, 12, 20)),
        0,
      );
      expect(
        segment(endCol: 7).pastColumnCount(week, DateTime(2026, 12, 20)),
        0,
      );
    });

    test('splitAt joins both halves seamlessly and keeps outer flags', () {
      final original = segment(
        startCol: 0,
        endCol: 5,
        continuesFromPrevious: true,
        continuesToNext: false,
      );
      final (past, active) = original.splitAt(3);

      expect(past.event, same(event));
      expect(past.occurrenceStart, event.date);
      expect(past.line, 1);
      expect(past.startCol, 0);
      expect(past.endCol, 2);
      expect(past.continuesFromPrevious, isTrue);
      expect(past.continuesToNext, isTrue);

      expect(active.event, same(event));
      expect(active.occurrenceStart, event.date);
      expect(active.line, 1);
      expect(active.startCol, 3);
      expect(active.endCol, 5);
      expect(active.continuesFromPrevious, isTrue);
      expect(active.continuesToNext, isFalse);
    });

    test('splitAt asserts on invalid split column', () {
      final seg = segment(startCol: 1, endCol: 4);
      expect(() => seg.splitAt(1), throwsAssertionError);
      expect(() => seg.splitAt(5), throwsAssertionError);
    });
  });
}
