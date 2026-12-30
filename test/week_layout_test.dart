import 'dart:math';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/date_utils.dart';
import 'package:markday/src/week_layout.dart';

// A Monday.
final monday = DateTime(2026, 12, 14);

DateTime at(int day, int hour, [int minute = 0]) =>
    DateTime(2026, 12, 14 + day, hour, minute);

MarkdayEvent event(String title, DateTime date, [DateTime? end]) =>
    MarkdayEvent(title: title, date: date, end: end);

Duration time(int hour, [int minute = 0]) =>
    Duration(hours: hour, minutes: minute);

/// Lays out Monday and gives each visible event's (left, width).
Map<String, (double, double)> places(List<MarkdayEvent> events,
    {double width = 120}) {
  final layout = layoutDay(weekSegments(events, monday).first, width);
  expect(layout.more, isEmpty);
  return {
    for (final block in layout.blocks)
      block.segment.event.title: (block.left, block.width),
  };
}

void main() {
  group('columns', () {
    test('events that do not overlap get the full width', () {
      expect(
        places([
          event('A', at(0, 9), at(0, 10)),
          event('B', at(0, 11), at(0, 12)),
        ]),
        {'A': (0, 120), 'B': (0, 120)},
      );
    });

    test('two that overlap share the width', () {
      expect(
        places([
          event('B', at(0, 9, 30), at(0, 11)),
          event('A', at(0, 9), at(0, 10)),
        ]),
        {'A': (0, 60), 'B': (60, 60)},
      );
    });

    test('a chain is one cluster, and its ends share a column', () {
      expect(
        places([
          event('A', at(0, 9), at(0, 10)),
          event('B', at(0, 9, 30), at(0, 11)),
          event('C', at(0, 10, 30), at(0, 12)),
        ]),
        {'A': (0, 60), 'B': (60, 60), 'C': (0, 60)},
      );
    });

    test('identical times go side by side in the order given', () {
      expect(
        places([
          event('A', at(0, 9), at(0, 10)),
          event('B', at(0, 9), at(0, 10)),
          event('C', at(0, 9), at(0, 10)),
        ]),
        {'A': (0, 40), 'B': (40, 40), 'C': (80, 40)},
      );
    });

    test('the longer of two that start together goes first', () {
      expect(
        places([
          event('short', at(0, 9), at(0, 10)),
          event('long', at(0, 9), at(0, 12)),
        ]),
        {'long': (0, 60), 'short': (60, 60)},
      );
    });

    test('touching events do not overlap', () {
      expect(
        places([
          event('A', at(0, 9), at(0, 10)),
          event('B', at(0, 10), at(0, 11)),
        ]),
        {'A': (0, 120), 'B': (0, 120)},
      );
    });

    test('an event can use the column of one that ends as it starts', () {
      expect(
        places([
          event('A', at(0, 9), at(0, 11)),
          event('B', at(0, 9), at(0, 10)),
          event('C', at(0, 10), at(0, 11)),
        ]),
        {'A': (0, 60), 'B': (60, 60), 'C': (60, 60)},
      );
    });

    test('a 5-minute event does not cover the one right after it', () {
      final events = [
        event('A', at(0, 10), at(0, 10, 5)),
        event('B', at(0, 10, 5), at(0, 10, 30)),
      ];
      expect(places(events), {'A': (0, 60), 'B': (60, 60)});
      expect(weekSegments(events, monday).first.first.end, time(10, 15));
    });
  });

  group('segments', () {
    /// Every segment as (day, start, end, from previous, to next).
    List<(int, Duration, Duration, bool, bool)> cut(MarkdayEvent event) => [
          for (final segments in weekSegments([event], monday))
            for (final s in segments)
              (
                s.day,
                s.start,
                s.end,
                s.continuesFromPrevious,
                s.continuesToNext
              ),
        ];

    test('an overnight event is cut at midnight', () {
      expect(cut(event('A', at(1, 22), at(2, 2))), [
        (1, time(22), time(24), false, true),
        (2, time(0), time(2), true, false),
      ]);
    });

    test('a multi-day event fills the days in between', () {
      expect(cut(event('A', at(1, 9), at(3, 18))), [
        (1, time(9), time(24), false, true),
        (2, time(0), time(24), true, true),
        (3, time(0), time(18), true, false),
      ]);
    });

    test('is cut to the week shown', () {
      expect(cut(event('A', at(-2, 9), at(0, 8))), [
        (0, time(0), time(8), true, false),
      ]);
      expect(cut(event('A', at(6, 20), at(8, 8))), [
        (6, time(20), time(24), false, true),
      ]);
      expect(cut(event('A', at(-3, 9), at(9, 9))), [
        for (var day = 0; day < 7; day++) (day, time(0), time(24), true, true),
      ]);
      expect(cut(event('A', at(-1, 9), at(-1, 10))), isEmpty);
      expect(cut(event('A', at(7, 0), at(7, 1))), isEmpty);
    });

    test('one that ends exactly at midnight stays on its day', () {
      expect(cut(event('A', at(1, 22), at(2, 0))), [
        (1, time(22), time(24), false, false),
      ]);
      expect(cut(event('A', at(-1, 22), at(0, 0))), isEmpty);
    });

    test('one without an end is 15 minutes long, on its own day', () {
      expect(cut(event('A', at(1, 9))), [
        (1, time(9), time(9, 15), false, false),
      ]);
      expect(cut(event('A', at(1, 23, 59))), [
        (1, time(23, 45), time(24), false, false),
      ]);
    });

    test('an end that is not after the start counts as no end', () {
      for (final end in [at(1, 9), at(1, 8), at(0, 9)]) {
        final segment =
            weekSegments([event('A', at(1, 9), end)], monday)[1].single;
        expect((segment.start, segment.end), (time(9), time(9, 15)));
        expect(segment.occurrenceEnd, isNull);
      }
    });

    test('recurring events know which occurrence they are', () {
      final overnight = MarkdayEvent(
        title: 'A',
        date: at(-14, 22),
        end: at(-13, 2),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.sunday, DateTime.wednesday},
        ),
      );
      final segments = weekSegments([overnight], monday);
      expect(
        [
          for (final s in segments.expand((day) => day))
            (s.day, s.start, s.occurrenceStart, s.occurrenceEnd),
        ],
        [
          // The second half of the one on the Sunday before.
          (0, time(0), at(-1, 22), at(0, 2)),
          (2, time(22), at(2, 22), at(3, 2)),
          (3, time(0), at(2, 22), at(3, 2)),
          (6, time(22), at(6, 22), at(7, 2)),
        ],
      );
    });

    test('keeps clock times in weeks when daylight saving changes', () {
      // Whatever zone this runs in, one of these weeks may have a change.
      for (var week = 0; week < 53; week++) {
        final start = DateTime(2026, 1, 5 + week * 7);
        final days = weekSegments([
          MarkdayEvent(
            title: 'A',
            date: DateTime(2026, 1, 5, 9),
            end: DateTime(2026, 1, 5, 10),
            recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.daily),
          ),
        ], start);
        for (final segments in days) {
          expect(segments.single.start, time(9));
          expect(segments.single.end, time(10));
        }
      }
    });

    test('UTC events are placed at their local day and time', () {
      final start = DateTime.utc(2026, 12, 15, 9);
      final shown = start.toLocal();
      final segments = weekSegments([
        event('A', start, DateTime.utc(2026, 12, 15, 10)),
      ], monday);

      final day = dayNumber(shown) - dayNumber(monday);
      expect(segments[day].single.start, time(shown.hour, shown.minute));
      expect(segments[day].single.occurrenceStart, shown);
      expect(segments[day].single.occurrenceStart.isUtc, isFalse);
    });
  });

  group('when the columns do not fit', () {
    // A day of a 360 px wide week view.
    const phoneDay = (360 - 40) / 7;

    test('shows what fits and a +N at the time of the rest', () {
      final layout = layoutDay(
        weekSegments([
          event('A', at(0, 9), at(0, 13)),
          event('B', at(0, 9, 30), at(0, 10, 30)),
          event('C', at(0, 10), at(0, 11)),
          event('D', at(0, 12), at(0, 12, 30)),
        ], monday)
            .first,
        phoneDay,
      );

      final block = layout.blocks.single;
      expect(block.segment.event.title, 'A');
      expect(block.width, closeTo(minColumnWidth, 1));

      expect(
        [
          for (final more in layout.more)
            (
              more.hidden.map((s) => s.event.title).join(),
              more.start,
              more.end
            ),
        ],
        [('BC', time(9, 30), time(11)), ('D', time(12), time(12, 30))],
      );
      for (final more in layout.more) {
        expect(more.left, block.left + block.width);
        expect(more.left + more.width, closeTo(phoneDay, 1e-9));
      }
    });

    test('an event on its own still gets the whole day', () {
      final layout = layoutDay(
        weekSegments([event('A', at(0, 9), at(0, 10))], monday).first,
        20,
      );
      expect(layout.blocks.single.width, 20);
    });
  });

  test('no two blocks ever cover each other, and none goes missing', () {
    final random = Random(28);
    for (var round = 0; round < 400; round++) {
      final events = [
        for (var i = 0; i < 1 + random.nextInt(40); i++)
          () {
            final start = at(random.nextInt(9) - 1, random.nextInt(24),
                random.nextInt(12) * 5);
            // Mostly short, some over midnight, some without an end.
            final minutes =
                random.nextInt(random.nextInt(10) == 0 ? 3000 : 180);
            return event('$i', start,
                minutes == 0 ? null : start.add(Duration(minutes: minutes)));
          }(),
      ];
      final width = 20 + random.nextDouble() * 200;

      for (final segments in weekSegments(events, monday)) {
        final layout = layoutDay(segments, width);
        Rect rect(Duration start, Duration end, double left, double width) =>
            Rect.fromLTRB(left, start.inMicroseconds / 6e7, left + width,
                end.inMicroseconds / 6e7);
        final rects = [
          for (final b in layout.blocks)
            rect(b.segment.start, b.segment.end, b.left, b.width),
          for (final m in layout.more) rect(m.start, m.end, m.left, m.width),
        ];

        for (var i = 0; i < rects.length; i++) {
          expect(rects[i].left, greaterThanOrEqualTo(0));
          expect(rects[i].right, lessThanOrEqualTo(width + 1e-6));
          expect(rects[i].top, greaterThanOrEqualTo(0));
          expect(rects[i].bottom, lessThanOrEqualTo(24 * 60));
          expect(rects[i].height, greaterThanOrEqualTo(15));
          for (var j = i + 1; j < rects.length; j++) {
            final overlap = rects[i].intersect(rects[j]);
            expect(overlap.width > 1e-6 && overlap.height > 1e-6, isFalse,
                reason: 'round $round: ${rects[i]} and ${rects[j]}');
          }
        }

        final shown = [
          for (final b in layout.blocks) b.segment,
          for (final m in layout.more) ...m.hidden,
        ];
        expect(shown, hasLength(segments.length));
        expect(shown.toSet(), segments.toSet());
      }
    }
  });

  group('showsInAllDayStrip', () {
    test('picks events of 24 hours or more', () {
      expect(showsInAllDayStrip(event('A', at(0, 9), at(1, 9))), isTrue);
      expect(showsInAllDayStrip(event('A', at(0, 9), at(4, 8))), isTrue);
      expect(showsInAllDayStrip(event('A', at(0, 0), at(1, 0))), isTrue);
    });

    test('leaves shorter ones in the hours, even over midnight', () {
      expect(showsInAllDayStrip(event('A', at(0, 22), at(1, 2))), isFalse);
      expect(showsInAllDayStrip(event('A', at(0, 9), at(1, 8, 59))), isFalse);
      expect(showsInAllDayStrip(event('A', at(0, 9), at(0, 18))), isFalse);
    });

    test('leaves events without a usable end in the hours', () {
      expect(showsInAllDayStrip(event('A', at(0, 9))), isFalse);
      expect(showsInAllDayStrip(event('A', at(0, 9), at(0, 9))), isFalse);
      expect(showsInAllDayStrip(event('A', at(2, 9), at(0, 9))), isFalse);
    });

    test('counts on the clock, whatever daylight saving does', () {
      // Clocks go forward in Europe and back in the US on these nights, so a
      // day there may have 23 or 25 hours.
      expect(
        showsInAllDayStrip(
            event('A', DateTime(2026, 3, 28, 9), DateTime(2026, 3, 29, 9))),
        isTrue,
      );
      expect(
        showsInAllDayStrip(
            event('A', DateTime(2026, 11, 1, 9), DateTime(2026, 11, 2, 8))),
        isFalse,
      );
    });
  });

  group('allDayStripLayout', () {
    test('gives each occurrence one bar that keeps its line', () {
      final layout = allDayStripLayout([
        event('Mon-Wed', at(0, 9), at(2, 18)),
        event('Tue-Fri', at(1, 9), at(4, 18)),
        event('Thu-Sat', at(3, 9), at(5, 18)),
      ], monday);
      expect(layout.lineCount, 2);
      expect(
        [
          for (final s in layout.segments)
            (s.event.title, s.startCol, s.endCol, s.line),
        ],
        [
          ('Mon-Wed', 0, 2, 0),
          ('Tue-Fri', 1, 4, 1),
          ('Thu-Sat', 3, 5, 0),
        ],
      );
    });

    test('cuts bars at the edges of the week', () {
      final layout = allDayStripLayout([
        event('camp', at(-2, 9), at(9, 18)),
      ], monday);
      final segment = layout.segments.single;
      expect((segment.startCol, segment.endCol), (0, 6));
      expect(segment.continuesFromPrevious, isTrue);
      expect(segment.continuesToNext, isTrue);
      expect(segment.occurrenceStart, at(-2, 9));
    });

    test('follows the week, whichever day it starts on', () {
      final segment = allDayStripLayout([
        event('A', at(-1, 9), at(0, 18)),
      ], at(-1, 0))
          .segments
          .single;
      expect((segment.startCol, segment.endCol), (0, 1));
    });

    test('puts a whole day on that day only', () {
      final segment = allDayStripLayout([
        event('A', at(2, 0), at(3, 0)),
      ], monday)
          .segments
          .single;
      expect((segment.startCol, segment.endCol), (2, 2));
    });

    test('gives each time a repeating event happens its own bar', () {
      final layout = allDayStripLayout([
        MarkdayEvent(
          title: 'A',
          date: at(-7, 9),
          end: at(-6, 18),
          recurrence: MarkdayRecurrence(
            frequency: MarkdayFrequency.weekly,
            weekdays: {DateTime.monday, DateTime.thursday},
          ),
        ),
      ], monday);
      expect(
        [for (final s in layout.segments) (s.startCol, s.endCol, s.line)],
        [(0, 1, 0), (3, 4, 0)],
      );
      expect(layout.segments.last.occurrenceStart, at(3, 9));
    });
  });

  test('occurrenceEnd moves the end with each occurrence', () {
    final weekly = event('A', at(0, 22), at(1, 2));
    expect(occurrenceEnd(weekly, at(7, 22)), at(8, 2));
    expect(occurrenceEnd(event('A', at(0, 9)), at(0, 9)), isNull);
  });
}
