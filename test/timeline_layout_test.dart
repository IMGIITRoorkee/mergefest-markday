import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/timeline_layout.dart';

void main() {
  final today = DateTime(2026, 12, 18);

  group('orderTimelineGroups', () {
    test('orders by earliest upcoming event and puts ungrouped last', () {
      final events = [
        MarkdayEvent(title: 'Ungrouped', date: DateTime(2026, 12, 18)),
        MarkdayEvent(
          title: 'Globex OA',
          date: DateTime(2026, 12, 22),
          group: 'Globex',
        ),
        MarkdayEvent(
          title: 'Acme OA',
          date: DateTime(2026, 12, 19),
          group: 'Acme Corp',
        ),
        MarkdayEvent(
          title: 'Past Corp Deadline',
          date: DateTime(2026, 12, 10),
          group: 'Past Corp',
        ),
      ];

      final groups = orderTimelineGroups(events, today: today);
      expect(groups, ['Acme Corp', 'Globex', 'Past Corp', null]);
    });

    test('respects explicit groupOrder before remaining groups', () {
      final events = [
        MarkdayEvent(
          title: 'A',
          date: DateTime(2026, 12, 19),
          group: 'Acme',
        ),
        MarkdayEvent(
          title: 'B',
          date: DateTime(2026, 12, 20),
          group: 'Beta',
        ),
        MarkdayEvent(title: 'U', date: DateTime(2026, 12, 18)),
      ];

      final groups = orderTimelineGroups(
        events,
        today: today,
        groupOrder: ['Beta'],
      );
      expect(groups, ['Beta', 'Acme', null]);
    });
  });

  group('layoutGroupOccurrences', () {
    test('stacks same-day and nearby events without overlapping pixels', () {
      final events = [
        MarkdayEvent(
          title: 'Resume deadline',
          date: DateTime(2026, 12, 18, 9),
          group: 'Acme',
        ),
        MarkdayEvent(
          title: 'Online assessment',
          date: DateTime(2026, 12, 18, 18),
          group: 'Acme',
        ),
        MarkdayEvent(
          title: 'Interview',
          date: DateTime(2026, 12, 19, 10),
          group: 'Acme',
        ),
        MarkdayEvent(
          title: 'Offer',
          date: DateTime(2026, 12, 30, 10),
          group: 'Acme',
        ),
      ];

      final row = layoutGroupOccurrences(
        group: 'Acme',
        events: events,
        firstDay: DateTime(2026, 12, 15),
        lastDay: DateTime(2027, 1, 15),
        dayWidth: 20.0,
        minLabelPillWidth: 80.0,
      );

      expect(row.laneCount, 3);
      expect(row.bars[0].lane, 0);
      expect(row.bars[1].lane, 1);
      expect(row.bars[2].lane, 2);
      // Dec 30 is far enough right to reuse lane 0.
      expect(row.bars[3].lane, 0);

      // Verify no two bars in the same lane overlap horizontally.
      for (var i = 0; i < row.bars.length; i++) {
        for (var j = i + 1; j < row.bars.length; j++) {
          final a = row.bars[i];
          final b = row.bars[j];
          if (a.lane == b.lane) {
            expect(a.left + a.width <= b.left || b.left + b.width <= a.left,
                isTrue);
          }
        }
      }
    });

    test('switches to compact pills when zoomed out to ~6 months', () {
      final events = [
        MarkdayEvent(
          title: 'Daily standup',
          date: DateTime(2026, 12, 18),
          group: 'Team',
          recurrence: MarkdayRecurrence(
            frequency: MarkdayFrequency.daily,
            count: 30,
          ),
        ),
      ];

      final row = layoutGroupOccurrences(
        group: 'Team',
        events: events,
        firstDay: DateTime(2026, 12, 1),
        lastDay: DateTime(2027, 6, 1),
        dayWidth: 2.5,
      );

      expect(row.bars.length, 30);
      expect(row.bars.first.compact, isTrue);
      // Compact pills keep daily recurring rows shallow even at 2.5px/day.
      expect(row.laneCount, lessThanOrEqualTo(4));
    });
  });

  group('zoomScrollOffset', () {
    test('keeps anchored day under focalX fixed in LTR and RTL', () {
      const oldW = 15.0;
      const newW = 30.0;
      const scroll = 300.0;
      const focalX = 120.0;
      const viewportW = 400.0;

      final nextLtr = zoomScrollOffset(
        currentScrollOffset: scroll,
        localFocalX: focalX,
        viewportWidth: viewportW,
        oldDayWidth: oldW,
        newDayWidth: newW,
        maxScrollExtent: 5000.0,
        isRtl: false,
      );
      expect(
          (scroll + focalX) / oldW, closeTo((nextLtr + focalX) / newW, 1e-6));

      final nextRtl = zoomScrollOffset(
        currentScrollOffset: scroll,
        localFocalX: focalX,
        viewportWidth: viewportW,
        oldDayWidth: oldW,
        newDayWidth: newW,
        maxScrollExtent: 5000.0,
        isRtl: true,
      );
      const trailingFocal = viewportW - focalX;
      expect(
        (scroll + trailingFocal) / oldW,
        closeTo((nextRtl + trailingFocal) / newW, 1e-6),
      );
    });
  });
}
