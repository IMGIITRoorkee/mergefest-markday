import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('groups upcoming events by day, sorts by time, skips empty days',
      (tester) async {
    final start = DateTime(2026, 12, 10, 12);
    final events = [
      MarkdayEvent(
        title: 'Past deadline',
        date: DateTime(2026, 12, 9, 23, 59),
      ),
      MarkdayEvent(
        title: 'Globex interview',
        date: DateTime(2026, 12, 12, 10),
      ),
      MarkdayEvent(
        title: 'Acme OA',
        date: DateTime(2026, 12, 10, 18),
      ),
      MarkdayEvent(
        title: 'Acme morning briefing',
        date: DateTime(2026, 12, 10, 9),
      ),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(events: events, startDate: start)),
    );

    expect(find.text('Past deadline'), findsNothing);
    expect(find.text('Wednesday, December 9, 2026'), findsNothing);
    // December 11 has no events, so its heading is skipped.
    expect(find.text('Friday, December 11, 2026'), findsNothing);

    expect(find.text('Thursday, December 10, 2026'), findsOneWidget);
    expect(find.text('Saturday, December 12, 2026'), findsOneWidget);

    final morningY = tester.getTopLeft(find.text('Acme morning briefing')).dy;
    final oaY = tester.getTopLeft(find.text('Acme OA')).dy;
    final dec12HeadingY =
        tester.getTopLeft(find.text('Saturday, December 12, 2026')).dy;
    final interviewY = tester.getTopLeft(find.text('Globex interview')).dy;

    expect(morningY, lessThan(oaY));
    expect(oaY, lessThan(dec12HeadingY));
    expect(dec12HeadingY, lessThan(interviewY));
  });

  testWidgets('preserves order for events at the same time', (tester) async {
    final sameTime = DateTime(2026, 12, 15, 14, 30);
    final events = [
      MarkdayEvent(title: 'First slot', date: sameTime),
      MarkdayEvent(title: 'Second slot', date: sameTime),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(events: events, startDate: DateTime(2026, 12, 15))),
    );

    expect(
      tester.getTopLeft(find.text('First slot')).dy,
      lessThan(tester.getTopLeft(find.text('Second slot')).dy),
    );
  });

  testWidgets('handles events just before and after midnight', (tester) async {
    final beforeMidnight = DateTime(2026, 12, 10, 23, 59);
    final atMidnight = DateTime(2026, 12, 11, 0, 0);
    final afterMidnight = DateTime(2026, 12, 11, 0, 1);

    final events = [
      MarkdayEvent(title: 'After midnight', date: afterMidnight),
      MarkdayEvent(title: 'Before midnight', date: beforeMidnight),
      MarkdayEvent(title: 'At midnight', date: atMidnight),
    ];

    // Starting on Dec 10: all three appear under their respective day headings.
    await tester.pumpWidget(
      wrap(MarkdayAgenda(events: events, startDate: DateTime(2026, 12, 10))),
    );

    expect(find.text('Thursday, December 10, 2026'), findsOneWidget);
    expect(find.text('Friday, December 11, 2026'), findsOneWidget);

    final beforeY = tester.getTopLeft(find.text('Before midnight')).dy;
    final dec11Y = tester.getTopLeft(find.text('Friday, December 11, 2026')).dy;
    final atY = tester.getTopLeft(find.text('At midnight')).dy;
    final afterY = tester.getTopLeft(find.text('After midnight')).dy;

    expect(beforeY, lessThan(dec11Y));
    expect(dec11Y, lessThan(atY));
    expect(atY, lessThan(afterY));

    // Starting on Dec 11: 23:59 on Dec 10 is excluded; 00:00 on Dec 11 stays.
    await tester.pumpWidget(
      wrap(MarkdayAgenda(events: events, startDate: DateTime(2026, 12, 11))),
    );

    expect(find.text('Before midnight'), findsNothing);
    expect(find.text('Thursday, December 10, 2026'), findsNothing);
    expect(find.text('At midnight'), findsOneWidget);
    expect(find.text('After midnight'), findsOneWidget);
  });

  testWidgets('shows default and custom empty states when no upcoming events',
      (tester) async {
    final pastOnly = [
      MarkdayEvent(title: 'Old test', date: DateTime(2026, 12, 1)),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(events: pastOnly, startDate: DateTime(2026, 12, 10))),
    );
    expect(find.text('No upcoming events.'), findsOneWidget);

    await tester.pumpWidget(
      wrap(MarkdayAgenda(
        events: const [],
        startDate: DateTime(2026, 12, 10),
        emptyState: const Text('All caught up!'),
      )),
    );
    expect(find.text('All caught up!'), findsOneWidget);
    expect(find.text('No upcoming events.'), findsNothing);
  });

  testWidgets('supports eventBuilder and scrolling', (tester) async {
    final events = [
      for (var i = 0; i < 20; i++)
        MarkdayEvent(
          title: 'Event $i',
          date: DateTime(2026, 12, 10 + i, 10),
        ),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(
        events: events,
        startDate: DateTime(2026, 12, 10),
        eventBuilder: (context, event, day) => SizedBox(
          height: 60,
          child: Text('Custom: ${event.title}'),
        ),
      )),
    );

    expect(find.text('Custom: Event 0'), findsOneWidget);
    expect(find.text('Custom: Event 19'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Custom: Event 19'),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Custom: Event 19'), findsOneWidget);
  });

  testWidgets('expands recurring events from startDate and sorts by time',
      (tester) async {
    final events = [
      MarkdayEvent(
        title: 'Weekly test',
        date: DateTime(2026, 12, 3, 9), // Thursday before startDate
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 3, // Dec 3, Dec 10, Dec 17
        ),
      ),
      MarkdayEvent(
        title: 'Afternoon OA',
        date: DateTime(2026, 12, 10, 14),
      ),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(
        events: events,
        startDate: DateTime(2026, 12, 10),
      )),
    );

    expect(find.text('Thursday, December 3, 2026'), findsNothing);
    expect(find.text('Thursday, December 10, 2026'), findsOneWidget);
    expect(find.text('Thursday, December 17, 2026'), findsOneWidget);
    expect(find.text('Weekly test'), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.text('Weekly test').first).dy,
      lessThan(tester.getTopLeft(find.text('Afternoon OA')).dy),
    );
  });

  testWidgets('passes each occurrence day to eventBuilder for recurring events',
      (tester) async {
    final builtDays = <DateTime>[];
    final events = [
      MarkdayEvent(
        title: 'Algorithms class test',
        date: DateTime(2026, 12, 3, 9),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 3, // Dec 3, Dec 10, Dec 17
        ),
      ),
    ];

    await tester.pumpWidget(
      wrap(MarkdayAgenda(
        events: events,
        startDate: DateTime(2026, 12, 10),
        eventBuilder: (context, event, day) {
          builtDays.add(day);
          return Text('${event.title} (${day.year}-${day.month}-${day.day})');
        },
      )),
    );

    expect(builtDays, [DateTime(2026, 12, 10), DateTime(2026, 12, 17)]);
    expect(find.text('Algorithms class test (2026-12-10)'), findsOneWidget);
    expect(find.text('Algorithms class test (2026-12-17)'), findsOneWidget);
  });

  group('an event that has already started', () {
    final drive = MarkdayEvent(
      title: 'Hiring drive',
      date: DateTime(2026, 12, 21, 9),
      end: DateTime(2026, 12, 23, 17),
    );

    testWidgets('is listed under the first day, with its dates',
        (tester) async {
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [drive],
        startDate: DateTime(2026, 12, 22),
      )));

      expect(find.text('Tuesday, December 22, 2026'), findsOneWidget);
      expect(find.text('Hiring drive'), findsOneWidget);
      expect(find.text('Dec 21 – Dec 23'), findsOneWidget);
    });

    testWidgets('shows on its last day', (tester) async {
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [drive],
        startDate: DateTime(2026, 12, 23, 18),
      )));

      expect(find.text('Wednesday, December 23, 2026'), findsOneWidget);
      expect(find.text('Hiring drive'), findsOneWidget);
    });

    testWidgets('is gone once it has ended', (tester) async {
      final talk = MarkdayEvent(
        title: 'Night talk',
        date: DateTime(2026, 12, 21, 20),
        end: DateTime(2026, 12, 22),
      );
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [drive, talk],
        startDate: DateTime(2026, 12, 24),
        emptyState: const Text('Nothing coming up'),
      )));

      expect(find.text('Hiring drive'), findsNothing);
      expect(find.text('Night talk'), findsNothing);
      expect(find.text('Nothing coming up'), findsOneWidget);
    });

    testWidgets(
        'stays under its start day, with its time, when that is in range',
        (tester) async {
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [drive],
        startDate: DateTime(2026, 12, 20),
      )));

      expect(find.text('Monday, December 21, 2026'), findsOneWidget);
      expect(find.text('Hiring drive'), findsOneWidget);
      expect(find.text('9:00 AM – Dec 23, 5:00 PM'), findsOneWidget);
    });

    testWidgets('respects endDate', (tester) async {
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [drive],
        startDate: DateTime(2026, 12, 22),
        endDate: DateTime(2026, 12, 22),
      )));

      expect(find.text('Hiring drive'), findsOneWidget);
    });

    testWidgets('overlapping repeats give the first day one row',
        (tester) async {
      final camp = MarkdayEvent(
        title: 'Daily camp',
        date: DateTime(2026, 12, 21, 9),
        end: DateTime(2026, 12, 22, 17),
        recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.daily),
      );
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [camp],
        startDate: DateTime(2026, 12, 22),
        endDate: DateTime(2026, 12, 22),
      )));
      expect(find.text('Daily camp'), findsOneWidget);
      expect(find.text('9:00 AM – Dec 23, 5:00 PM'), findsOneWidget);
    });

    testWidgets('a repeating event that is on is listed under the first day',
        (tester) async {
      final camp = MarkdayEvent(
        title: 'Weekend camp',
        date: DateTime(2026, 12, 5, 9),
        end: DateTime(2026, 12, 6, 17),
        recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
      );
      await tester.pumpWidget(wrap(MarkdayAgenda(
        events: [camp],
        startDate: DateTime(2026, 12, 13),
        endDate: DateTime(2026, 12, 19),
      )));

      // The one from the 12th is still on; the next starts on the 19th.
      expect(find.text('Sunday, December 13, 2026'), findsOneWidget);
      expect(find.text('Saturday, December 19, 2026'), findsOneWidget);
      expect(find.text('Weekend camp'), findsNWidgets(2));
      expect(find.text('Dec 12 – Dec 13'), findsOneWidget);
      expect(find.text('9:00 AM – Dec 20, 5:00 PM'), findsOneWidget);
    });
  });
}
