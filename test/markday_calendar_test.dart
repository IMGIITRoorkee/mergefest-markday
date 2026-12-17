import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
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

  group('isDayEnabled', () {
    // December 2026 starts on a Tuesday, so its grid runs from Monday
    // 30 November to Sunday 3 January. Sundays fall on 6, 13, 20 and 27.
    bool noSundays(DateTime day) => day.weekday != DateTime.sunday;

    Color? colorOf(WidgetTester tester, Finder day) =>
        tester.widget<Text>(day).style?.color;

    Finder selectedDays(WidgetTester tester) {
      final onPrimary = Theme.of(
        tester.element(find.byType(MarkdayCalendar)),
      ).colorScheme.onPrimary;
      return find.byWidgetPredicate(
        (w) => w is Text && w.style?.color == onPrimary,
      );
    }

    testWidgets('does not select or report a disabled day', (tester) async {
      final tapped = <DateTime>[];

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          onDaySelected: (day, events) => tapped.add(day),
        )),
      );

      await tester.tap(find.text('13'));
      await tester.pump();
      expect(tapped, isEmpty);
      expect(selectedDays(tester), findsNothing);

      await tester.tap(find.text('10'));
      await tester.pump();
      expect(tapped, [DateTime(2026, 12, 10)]);
      expect(selectedDays(tester), findsOneWidget);
    });

    testWidgets('does not select a disabled day outside the month',
        (tester) async {
      DateTime? tapped;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: (day) => day.month == 12,
          onDaySelected: (day, events) => tapped = day,
        )),
      );

      // The first '30' is Monday 30 November, shown before the 1st.
      await tester.tap(find.text('30').first);
      await tester.pump();

      expect(tapped, isNull);
      expect(find.text('December 2026'), findsOneWidget);
    });

    testWidgets('lets every day be selected when it is null', (tester) async {
      final tapped = <DateTime>[];

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          onDaySelected: (day, events) => tapped.add(day),
        )),
      );

      await tester.tap(find.text('13'));
      await tester.pump();

      expect(tapped, [DateTime(2026, 12, 13)]);
    });

    testWidgets('keeps the dots on a disabled day', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          events: [
            MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 13, 9)),
            MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 13, 14)),
          ],
        )),
      );

      expect(find.byType(MarkerDot), findsNWidgets(2));
    });

    testWidgets('keeps a recurring event on a disabled day', (tester) async {
      final event = MarkdayEvent(
        title: 'Coding round',
        date: DateTime(2026, 12, 5, 9),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.saturday, DateTime.sunday},
          count: 4,
        ),
      );
      final tapped = <DateTime>[];
      List<MarkdayEvent>? tappedEvents;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          events: [event],
          onDaySelected: (day, events) {
            tapped.add(day);
            tappedEvents = events;
          },
        )),
      );

      // On 5, 6, 12 and 13 December: the disabled Sundays keep their dots and
      // their place in the count, so there is nothing on the 19th.
      Finder dotsOn(String day) => find.descendant(
            of: find.widgetWithText(DayCell, day),
            matching: find.byType(MarkerDot),
          );
      for (final day in ['12', '13']) {
        expect(dotsOn(day), findsOneWidget);
      }
      expect(dotsOn('19'), findsNothing);
      expect(find.byType(MarkerDot), findsNWidgets(4));

      await tester.tap(find.text('13'));
      await tester.pump();
      expect(tapped, isEmpty);
      expect(selectedDays(tester), findsNothing);

      await tester.tap(find.text('12'));
      await tester.pump();
      expect(tapped, [DateTime(2026, 12, 12)]);
      expect(tappedEvents!.single, same(event));
    });

    testWidgets('fades a disabled day apart from enabled and outside days',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
        )),
      );

      final enabled = colorOf(tester, find.text('10'));
      final disabled = colorOf(tester, find.text('13'));
      final outside = colorOf(tester, find.text('30').first);

      expect(disabled, isNot(enabled));
      expect(disabled, isNot(outside));
    });

    testWidgets('clears a selected day that becomes disabled for good',
        (tester) async {
      Widget calendar(bool Function(DateTime) isDayEnabled) => wrap(
            MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              isDayEnabled: isDayEnabled,
            ),
          );

      await tester.pumpWidget(calendar((_) => true));
      await tester.tap(find.text('10'));
      await tester.pump();
      expect(selectedDays(tester), findsOneWidget);

      await tester.pumpWidget(calendar((day) => day.day != 10));
      expect(selectedDays(tester), findsNothing);

      // Enabling it again does not bring the selection back.
      await tester.pumpWidget(calendar((_) => true));
      expect(selectedDays(tester), findsNothing);
    });

    testWidgets('keeps the selection while its day stays enabled',
        (tester) async {
      Widget calendar(bool Function(DateTime) isDayEnabled) => wrap(
            MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              isDayEnabled: isDayEnabled,
            ),
          );

      await tester.pumpWidget(calendar((_) => true));
      await tester.tap(find.text('10'));
      await tester.pump();

      await tester.pumpWidget(calendar(noSundays));
      expect(selectedDays(tester), findsOneWidget);
    });

    testWidgets('still marks today when today is disabled', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(isDayEnabled: (_) => false)),
      );

      // Today is the only day drawn with a border.
      final todayRing = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).border != null,
      );
      expect(todayRing, findsOneWidget);
    });

    testWidgets('still changes months when every day is disabled',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: (_) => false,
        )),
      );

      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();

      expect(find.text('January 2027'), findsOneWidget);
    });
  });

  group('dimPastDays', () {
    // January 2020 is entirely in the past and January 2100 entirely in the
    // future, so these tests don't depend on today's date.
    Color? colorOf(WidgetTester tester, String day) =>
        tester.widget<Text>(find.text(day)).style?.color;

    List<Color> dotColors(WidgetTester tester) => [
          for (final dot in tester.widgetList<MarkerDot>(
            find.byType(MarkerDot),
          ))
            dot.color,
        ];

    ColorScheme colorsOf(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(MarkdayCalendar))).colorScheme;

    Future<void> pumpMonth(
      WidgetTester tester,
      DateTime month, {
      bool? dimPastDays,
      void Function(DateTime, List<MarkdayEvent>)? onDaySelected,
    }) {
      return tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: month,
          dimPastDays: dimPastDays ?? false,
          onDaySelected: onDaySelected,
          events: [
            MarkdayEvent(
              title: 'OA',
              date: DateTime(month.year, month.month, 15, 9),
            ),
          ],
        )),
      );
    }

    testWidgets('is off by default', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2020, 1),
          events: [MarkdayEvent(title: 'OA', date: DateTime(2020, 1, 15, 9))],
        )),
      );

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface);
      expect(dotColors(tester), [colors.primary]);
    });

    testWidgets('fades past days and their dots when on', (tester) async {
      await pumpMonth(tester, DateTime(2020, 1), dimPastDays: true);

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface.withAlpha(97));
      expect(dotColors(tester), [colors.primary.withAlpha(97)]);
    });

    testWidgets('leaves later days alone when on', (tester) async {
      await pumpMonth(tester, DateTime(2100, 1), dimPastDays: true);

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface);
      expect(dotColors(tester), [colors.primary]);
    });

    testWidgets('still lets a faded past day be tapped', (tester) async {
      final tapped = <DateTime>[];

      await pumpMonth(
        tester,
        DateTime(2020, 1),
        dimPastDays: true,
        onDaySelected: (day, events) => tapped.add(day),
      );
      await tester.tap(find.text('15'));
      await tester.pump();

      expect(tapped, [DateTime(2020, 1, 15)]);
    });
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
