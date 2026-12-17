import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

void main() {
  // Late in the day in UTC, so converting to Indian time would move it.
  final holiday = MarkdayEvent(
    title: 'Holiday',
    date: DateTime.utc(2026, 12, 15, 20),
    isAllDay: true,
  );
  final exam = MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 15, 0, 0));

  testWidgets('lists all-day events first, with a label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayDayEvents(
            day: DateTime(2026, 12, 15),
            events: [exam, holiday],
          ),
        ),
      ),
    );

    expect(find.text('All day'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Holiday')).dy,
      lessThan(tester.getTopLeft(find.text('Test')).dy),
    );
  });

  test('keeps the written date of an all-day event given in UTC', () {
    final days = occurrencesBetween(
      holiday,
      DateTime(2026, 12, 14),
      DateTime(2026, 12, 16),
    );

    expect(days.single.day, 15);
  });

  test('repeats an all-day event', () {
    final weekly = MarkdayEvent(
      title: 'Holiday',
      date: DateTime.utc(2026, 12, 15, 20),
      isAllDay: true,
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 2,
      ),
    );

    final days = occurrencesBetween(
      weekly,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
    );

    expect(days.map((day) => day.day), [15, 22]);
  });

  test('exports dates without a time', () {
    final ics = eventsToIcs([holiday]);

    expect(ics, contains('DTSTART;VALUE=DATE:20261215\r\n'));
    expect(ics, contains('DTEND;VALUE=DATE:20261216\r\n'));
  });

  test('builds all-day calendar links', () {
    expect(
      googleCalendarLink(holiday).queryParameters['dates'],
      '20261215/20261216',
    );
    final outlook = outlookCalendarLink(holiday).queryParameters;
    expect(outlook['startdt'], '2026-12-15');
    expect(outlook['enddt'], '2026-12-16');
    expect(outlook['allday'], 'true');
  });
}
