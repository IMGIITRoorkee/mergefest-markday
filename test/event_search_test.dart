import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

void main() {
  final jan1 = DateTime(2027, 1, 1);
  final jan31 = DateTime(2027, 1, 31);

  List<(String, DateTime)> search(List<MarkdayEvent> events, String query,
          {DateTime? firstDay, DateTime? lastDay}) =>
      searchEvents(events, query,
              firstDay: firstDay ?? jan1, lastDay: lastDay ?? jan31)
          .map((m) => (m.event.title, m.date))
          .toList();

  group('matching', () {
    final interviews = MarkdayEvent(
      title: 'Acme Corp interviews',
      date: DateTime(2027, 1, 12, 10),
    );
    final assessment = MarkdayEvent(
      title: 'Online assessment',
      date: DateTime(2027, 1, 8, 18),
      description: 'Globex, on HackerRank',
    );
    final events = [interviews, assessment];

    test('every word has to appear, in any order, at the start of a word', () {
      expect(search(events, 'acme interview'), [
        ('Acme Corp interviews', DateTime(2027, 1, 12, 10)),
      ]);
      expect(search(events, 'INTERVIEW   acme'), hasLength(1));
      expect(search(events, 'acme assessment'), isEmpty);
    });

    test('a word in the middle of a longer one is not a match', () {
      final events = [
        MarkdayEvent(title: 'Board meeting, Goa', date: DateTime(2027, 1, 4)),
        MarkdayEvent(title: 'OA round', date: DateTime(2027, 1, 5)),
        MarkdayEvent(title: 'Globex (OA)', date: DateTime(2027, 1, 6)),
      ];
      expect(search(events, 'oa').map((m) => m.$1), [
        'OA round',
        'Globex (OA)',
      ]);
    });

    test('symbols and other scripts are matched as typed', () {
      final events = [
        MarkdayEvent(title: 'C++ and ASP.NET test', date: DateTime(2027, 1, 4)),
        MarkdayEvent(title: 'दीक्षांत समारोह', date: DateTime(2027, 1, 5)),
      ];
      expect(search(events, 'c++'), hasLength(1));
      expect(search(events, '.net'), hasLength(1));
      expect(search(events, 'समा'), hasLength(1));
      expect(search(events, 'क्षांत'), isEmpty);
    });

    test('the description is searched too', () {
      expect(search(events, 'hackerrank'), [
        ('Online assessment', DateTime(2027, 1, 8, 18)),
      ]);
    });

    test('an empty or blank query finds nothing', () {
      expect(search(events, ''), isEmpty);
      expect(search(events, '   \n'), isEmpty);
    });

    test('events outside the range are left out', () {
      expect(search(events, 'acme', lastDay: DateTime(2027, 1, 11)), isEmpty);
      expect(search(events, 'acme', firstDay: DateTime(2027, 1, 13)), isEmpty);
    });

    test('a range that ends before it starts finds nothing', () {
      expect(
        search(events, 'acme', firstDay: jan31, lastDay: jan1),
        isEmpty,
      );
    });
  });

  test('matches come soonest first, then by time, then by title', () {
    final events = [
      MarkdayEvent(title: 'Globex test', date: DateTime(2027, 1, 20, 9)),
      MarkdayEvent(title: 'Acme test', date: DateTime(2027, 1, 5, 15)),
      MarkdayEvent(title: 'Initech test', date: DateTime(2027, 1, 5, 9)),
      MarkdayEvent(title: 'Hooli test', date: DateTime(2027, 1, 5, 15)),
    ];
    expect(search(events, 'test').map((m) => m.$1), [
      'Initech test',
      'Acme test',
      'Hooli test',
      'Globex test',
    ]);
  });

  group('recurring events', () {
    test('are found at each occurrence in the range, not only the first', () {
      final weekly = MarkdayEvent(
        title: 'Algorithms class test',
        date: DateTime(2026, 12, 7, 14),
        recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
      );
      expect(search([weekly], 'class test'), [
        for (final day in [4, 11, 18, 25])
          ('Algorithms class test', DateTime(2027, 1, day, 14)),
      ]);
    });

    test('skip the dates the rule skips and stop at its count', () {
      final daily = MarkdayEvent(
        title: 'Coding round',
        date: DateTime(2027, 1, 30, 20),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          count: 5,
          skipDates: {DateTime(2027, 2, 1)},
        ),
      );
      expect(
        search([daily], 'coding', lastDay: DateTime(2027, 2, 28))
            .map((m) => m.$2.day),
        [30, 31, 2, 3],
      );
    });

    test('stay quick with hundreds of events repeating daily', () {
      final events = [
        for (var i = 0; i < 300; i++)
          MarkdayEvent(
            title: 'Event $i',
            date: DateTime(2026, 1, 1 + i % 28, 9),
            recurrence: i.isEven
                ? MarkdayRecurrence(frequency: MarkdayFrequency.daily)
                : null,
          ),
      ];
      final watch = Stopwatch()..start();
      final matches = searchEvents(events, 'event 2',
          firstDay: jan1, lastDay: DateTime(2027, 12, 31));
      watch.stop();
      expect(matches, isNotEmpty);
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });
  });

  group('multi-day events', () {
    final fest = MarkdayEvent(
      title: 'Winter fest',
      date: DateTime(2027, 1, 10, 9),
      end: DateTime(2027, 1, 14, 18),
    );

    test('are found once, at their start', () {
      expect(search([fest], 'fest'), [
        ('Winter fest', DateTime(2027, 1, 10, 9)),
      ]);
    });

    test('are found when they started before the range and still go on', () {
      expect(search([fest], 'fest', firstDay: DateTime(2027, 1, 12)), [
        ('Winter fest', DateTime(2027, 1, 10, 9)),
      ]);
      expect(search([fest], 'fest', firstDay: DateTime(2027, 1, 15)), isEmpty);
    });

    test('that repeat are found once per occurrence', () {
      final camp = MarkdayEvent(
        title: 'Weekend camp',
        date: DateTime(2027, 1, 2, 9),
        end: DateTime(2027, 1, 4),
        recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
      );
      expect(
        search([camp], 'camp', firstDay: DateTime(2027, 1, 3))
            .map((m) => m.$2.day),
        [2, 9, 16, 23, 30],
      );
    });
  });
}
