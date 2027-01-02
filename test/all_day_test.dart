import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

void main() {
  group('All-day events', () {
    testWidgets('lists all-day events first and shows All day by default',
        (tester) async {
      final day = DateTime(2026, 12, 18);
      final events = [
        MarkdayEvent(title: 'Morning test', date: DateTime(2026, 12, 18, 9)),
        MarkdayEvent(title: 'Holiday', date: day, isAllDay: true),
        MarkdayEvent(title: 'Evening talk', date: DateTime(2026, 12, 18, 18)),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayDayEvents(day: day, events: events),
          ),
        ),
      );

      expect(find.text('All day'), findsOneWidget);
      expect(find.text('12:00 AM'), findsNothing);
      final holidayY = tester.getTopLeft(find.text('Holiday')).dy;
      final testY = tester.getTopLeft(find.text('Morning test')).dy;
      expect(holidayY, lessThan(testY));
    });

    testWidgets(
        'supports custom allDayLabel in MarkdayDayEvents and MarkdayAgenda',
        (tester) async {
      final day = DateTime(2026, 12, 18);
      final events = [
        MarkdayEvent(title: 'Apply by Friday', date: day, isAllDay: true),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayAgenda(
              events: events,
              startDate: day,
              allDayLabel: 'Todo el día',
            ),
          ),
        ),
      );

      expect(find.text('Todo el día'), findsOneWidget);
      expect(find.text('12:00 AM'), findsNothing);
    });

    test('keeps UTC all-day date on the exact calendar day everywhere', () {
      final utcHoliday = MarkdayEvent(
        title: 'Founders Day',
        date: DateTime.utc(2026, 12, 15),
        isAllDay: true,
      );

      expect(eventCoversDay(utcHoliday, DateTime(2026, 12, 15)), isTrue);
      expect(eventCoversDay(utcHoliday, DateTime(2026, 12, 14)), isFalse);
      expect(eventCoversDay(utcHoliday, DateTime(2026, 12, 16)), isFalse);

      final ics = eventsToIcs([utcHoliday], now: DateTime.utc(2026, 12, 1));
      expect(ics, contains('DTSTART;VALUE=DATE:20261215\r\n'));
      expect(ics, contains('DTEND;VALUE=DATE:20261216\r\n'));
    });

    test('exports multi-day and recurring all-day events as VALUE=DATE', () {
      final multi = MarkdayEvent(
        title: 'Winter break',
        date: DateTime(2026, 12, 24),
        end: DateTime(2026, 12, 26, 23, 59),
        isAllDay: true,
      );
      final recurring = MarkdayEvent(
        title: 'Monthly review',
        date: DateTime(2027, 1, 1),
        isAllDay: true,
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly,
          count: 3,
          skipDates: {DateTime(2027, 2, 1)},
        ),
      );

      final ics =
          eventsToIcs([multi, recurring], now: DateTime.utc(2026, 12, 1));
      expect(ics, contains('DTSTART;VALUE=DATE:20261224\r\n'));
      expect(ics, contains('DTEND;VALUE=DATE:20261227\r\n'));
      expect(ics, contains('DTSTART;VALUE=DATE:20270101\r\n'));
      expect(ics, contains('EXDATE;VALUE=DATE:20270201\r\n'));
    });

    test('builds date-only Google and Outlook links for all-day events', () {
      final multi = MarkdayEvent(
        title: 'Fest',
        date: DateTime(2026, 12, 24),
        end: DateTime(2026, 12, 26, 23, 59),
        isAllDay: true,
      );

      final google = googleCalendarLink(multi);
      expect(google.queryParameters['dates'], '20261224/20261227');

      final outlook = outlookCalendarLink(multi);
      expect(outlook.queryParameters['allday'], 'true');
      expect(outlook.queryParameters['startdt'], '2026-12-24');
      expect(outlook.queryParameters['enddt'], '2026-12-27');
    });

    testWidgets('places single-day all-day events in week view all-day strip',
        (tester) async {
      final day = DateTime(2026, 12, 16);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 500,
              child: MarkdayWeekView(
                initialWeek: day,
                events: [
                  MarkdayEvent(title: 'Holiday', date: day, isAllDay: true),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Holiday'), findsOneWidget);
    });
  });

  testWidgets('announces all-day events cleanly to screen readers in week view',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 500,
              child: MarkdayWeekView(
                initialWeek: DateTime(2026, 12, 21),
                allDayLabel: 'Full day',
                events: [
                  MarkdayEvent(
                    title: 'Holiday',
                    date: DateTime(2026, 12, 22),
                    isAllDay: true,
                  ),
                  MarkdayEvent(
                    title: 'Winter break',
                    date: DateTime(2026, 12, 24),
                    end: DateTime(2026, 12, 26, 23, 59),
                    isAllDay: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Holiday,'))).label,
        'Holiday, Full day',
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('^Winter break,')))
            .label,
        'Winter break, Full day, Thu, Dec 24 – Sat, Dec 26',
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
      'eventLoader keeps an all-day event and a midnight event with the same title and date separate when id is null',
      (tester) async {
    final day = DateTime(2026, 12, 18);
    final controller = MarkdayController(
      initialMonth: day,
      initialSelectedDay: day,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayCalendar(
            controller: controller,
            eventLoader: (_, __) async => [
              MarkdayEvent(title: 'Convocation', date: day, isAllDay: true),
              MarkdayEvent(title: 'Convocation', date: day, isAllDay: false),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.loadedEvents, hasLength(2));
    expect(controller.loadedEvents.where((e) => e.isAllDay), hasLength(1));
    expect(controller.loadedEvents.where((e) => !e.isAllDay), hasLength(1));
  });

  testWidgets('all-day event ending at midnight stops at the previous day',
      (tester) async {
    final event = MarkdayEvent(
      title: 'Camp',
      date: DateTime(2026, 12, 24),
      end: DateTime(2026, 12, 26),
      isAllDay: true,
    );

    final ics = eventsToIcs([event]);
    expect(ics, contains('DTSTART;VALUE=DATE:20261224'));
    expect(ics, contains('DTEND;VALUE=DATE:20261226'));
    expect(
      googleCalendarLink(event).queryParameters['dates'],
      '20261224/20261226',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayDayEvents(
            day: DateTime(2026, 12, 24),
            events: [event],
          ),
        ),
      ),
    );
    expect(find.text('All day · Dec 24 – Dec 25'), findsOneWidget);
  });
}
