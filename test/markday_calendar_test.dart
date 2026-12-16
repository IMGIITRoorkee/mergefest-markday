import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/event_markers.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('shows the initial month and moves between months',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    );
    expect(find.text('December 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('puts a dot under each event, at most three per day',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
          MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 10, 14)),
          for (var i = 0; i < 4; i++)
            MarkdayEvent(title: 'Interview $i', date: DateTime(2026, 12, 20)),
          // Not in the December grid, which ends on 3 January.
          MarkdayEvent(title: 'Later', date: DateTime(2027, 1, 5)),
        ],
      )),
    );

    // Two dots on the 10th, and three (not four) on the 20th.
    expect(find.byType(MarkerDot), findsNWidgets(5));
  });

  testWidgets('tapping a day selects it and reports its events',
      (tester) async {
    DateTime? tappedDay;
    List<MarkdayEvent>? tappedEvents;

    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
          MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 11)),
        ],
        onDaySelected: (day, events) {
          tappedDay = day;
          tappedEvents = events;
        },
      )),
    );

    await tester.tap(find.text('10'));
    await tester.pump();

    expect(tappedDay, DateTime(2026, 12, 10));
    expect(tappedEvents!.map((e) => e.title), ['OA']);
  });

  testWidgets('shows events at 9 AM on the last day of the grid',
      (tester) async {
    List<MarkdayEvent>? tappedEvents;
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        // The grid ends on Sunday 3 January.
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'One-off', date: DateTime(2027, 1, 3, 9)),
          MarkdayEvent(
            title: 'Weekly',
            date: DateTime(2026, 12, 27, 9),
            recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
          ),
        ],
        onDaySelected: (day, events) => tappedEvents = events,
      )),
    );

    // One on 27 December and two on 3 January.
    expect(find.byType(MarkerDot), findsNWidgets(3));
    await tester.tap(find.text('3').last);
    expect(tappedEvents!.map((e) => e.title), ['One-off', 'Weekly']);
  });

  testWidgets('marks a recurring event in each month', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2027, 1),
        events: [
          MarkdayEvent(
            title: 'Test',
            date: DateTime(2027, 1, 15, 9),
            recurrence: MarkdayRecurrence(
              frequency: MarkdayFrequency.monthly,
              monthDays: {15, 20},
              count: 3,
            ),
          ),
        ],
      )),
    );
    expect(find.byType(MarkerDot), findsNWidgets(2));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.byType(MarkerDot), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.byType(MarkerDot), findsNothing);
  });

  testWidgets('reports the original event for a later occurrence',
      (tester) async {
    final event = _CompanyEvent(
      company: 'Acme Corp',
      title: 'Class test',
      date: DateTime(2026, 11, 5, 9),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    DateTime? tappedDay;
    List<MarkdayEvent>? tappedEvents;
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [event],
        onDaySelected: (day, events) {
          tappedDay = day;
          tappedEvents = events;
        },
      )),
    );

    await tester.tap(find.text('10'));

    expect(tappedDay, DateTime(2026, 12, 10));
    expect(tappedEvents!.single, same(event));
  });

  testWidgets('shows an event added to the same list', (tester) async {
    final events = <MarkdayEvent>[];
    late StateSetter setState;
    await tester.pumpWidget(
      wrap(StatefulBuilder(builder: (context, setter) {
        setState = setter;
        return MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: events,
        );
      })),
    );
    expect(find.byType(MarkerDot), findsNothing);

    setState(
      () => events.add(
        MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
      ),
    );
    await tester.pump();

    expect(find.byType(MarkerDot), findsOneWidget);
  });
}

class _CompanyEvent extends MarkdayEvent {
  const _CompanyEvent({
    required this.company,
    required super.title,
    required super.date,
    super.recurrence,
  });

  final String company;
}
