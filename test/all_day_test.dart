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

  group('an all-day event with an end', () {
    // 24 to 26 December, in each of the ways the end can be written.
    final ends = {
      'in the evening of the last day': DateTime(2026, 12, 26, 18),
      'at midnight after the last day': DateTime(2026, 12, 27),
      'in UTC, late in the day': DateTime.utc(2026, 12, 26, 20),
    };

    for (final entry in ends.entries) {
      final trip = MarkdayEvent(
        title: 'Winter break',
        date: DateTime(2026, 12, 24),
        end: entry.value,
        isAllDay: true,
      );

      test('exports every day when the end is ${entry.key}', () {
        final ics = eventsToIcs([trip]);

        expect(ics, contains('DTSTART;VALUE=DATE:20261224\r\n'));
        expect(ics, contains('DTEND;VALUE=DATE:20261227\r\n'));
      });

      test('links every day when the end is ${entry.key}', () {
        expect(
          googleCalendarLink(trip).queryParameters['dates'],
          '20261224/20261227',
        );
        final outlook = outlookCalendarLink(trip).queryParameters;
        expect(outlook['startdt'], '2026-12-24');
        expect(outlook['enddt'], '2026-12-27');
      });
    }

    test('is one day when the end is not after the start', () {
      for (final end in [DateTime(2026, 12, 24), DateTime(2026, 12, 20)]) {
        final one = MarkdayEvent(
          title: 'Holiday',
          date: DateTime(2026, 12, 24),
          end: end,
          isAllDay: true,
        );

        expect(eventsToIcs([one]), contains('DTEND;VALUE=DATE:20261225\r\n'));
        expect(
          googleCalendarLink(one).queryParameters['dates'],
          '20261224/20261225',
        );
      }
    });

    test('exports the same days as the calendar shows', () {
      final trip = MarkdayEvent(
        title: 'Winter break',
        date: DateTime.utc(2026, 12, 24, 20),
        end: DateTime.utc(2026, 12, 26, 20),
        isAllDay: true,
      );

      final shown = [
        for (var day = 23; day <= 27; day++)
          eventCoversDay(trip, DateTime(2026, 12, day)),
      ];

      expect(shown, [false, true, true, true, false]);
      expect(eventsToIcs([trip]), contains('DTEND;VALUE=DATE:20261227\r\n'));
    });
  });

  test('keeps the same UID for an all-day event in any time zone', () {
    String uid(DateTime date) => eventsToIcs(
          [MarkdayEvent(title: 'Holiday', date: date, isAllDay: true)],
          now: DateTime.utc(2026, 12, 1),
        ).split('\r\n').firstWhere((line) => line.startsWith('UID:'));

    expect(uid(DateTime.utc(2026, 12, 15, 20)), uid(DateTime(2026, 12, 15)));
  });
}
