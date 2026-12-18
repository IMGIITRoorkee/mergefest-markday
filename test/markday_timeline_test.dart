import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

void main() {
  final today = DateTime(2026, 12, 18);

  testWidgets('renders group rows with ungrouped at bottom and handles tap', (
    tester,
  ) async {
    MarkdayEvent? tappedEvent;
    DateTime? tappedDay;

    final events = [
      MarkdayEvent(
        title: 'General briefing',
        date: DateTime(2026, 12, 18, 9),
      ),
      MarkdayEvent(
        title: 'Acme OA',
        date: DateTime(2026, 12, 19, 18),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Weekly sync',
        date: DateTime(2026, 12, 18, 11),
        group: 'Globex',
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 3,
        ),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(
            today: today,
            events: events,
            onEventTap: (event, day) {
              tappedEvent = event;
              tappedDay = day;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Acme Corp'), findsOneWidget);
    expect(find.text('Globex'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);

    // Ungrouped row is rendered below named groups.
    final acmeY = tester.getTopLeft(find.text('Acme Corp')).dy;
    final otherY = tester.getTopLeft(find.text('Other')).dy;
    expect(otherY, greaterThan(acmeY));

    await tester.tap(find.bySemanticsLabel('Acme OA'));
    await tester.pump();

    expect(tappedEvent?.title, 'Acme OA');
    expect(tappedDay, DateTime(2026, 12, 19, 18));
  });

  testWidgets('works on phone width, dark theme, and RTL without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Acme Corp assessment',
        date: DateTime(2026, 12, 18, 10),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Globex interview',
        date: DateTime(2026, 12, 20, 14),
        group: 'Globex',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MarkdayTimeline(today: today, events: events),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Acme Corp'), findsOneWidget);
    expect(find.text('Globex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders 100 groups and 1,000 events smoothly', (tester) async {
    final events = <MarkdayEvent>[
      for (var i = 0; i < 1000; i++)
        MarkdayEvent(
          title: 'Event $i',
          date: DateTime(2026, 12, 18 + (i % 180), 9 + (i % 8)),
          group: 'Company ${i % 100}',
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(
            today: today,
            firstDay: DateTime(2026, 12, 1),
            lastDay: DateTime(2027, 6, 1),
            events: events,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Company 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
