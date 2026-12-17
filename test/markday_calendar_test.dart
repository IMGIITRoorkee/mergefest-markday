import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/week_bars.dart';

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

  testWidgets('colours weekend numbers and labels, unless turned off',
      (tester) async {
    Color? colorOf(Finder finder) => tester.widget<Text>(finder).style?.color;

    await tester.pumpWidget(
      wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    );
    final colors = Theme.of(tester.element(find.text('12'))).colorScheme;

    // 12 December is a Saturday, 13 a Sunday, 11 a Friday.
    expect(colorOf(find.text('12')), colors.error);
    expect(colorOf(find.text('13')), colors.error);
    expect(colorOf(find.text('11')), colors.onSurface);
    // Both S labels.
    for (final label in tester.widgetList<Text>(find.text('S'))) {
      expect(label.style?.color, colors.error);
    }
    // 3 January, a Sunday from the next month, stays faded.
    expect(colorOf(find.text('3').last), colors.outline);

    // A selected weekend day keeps the readable selected style.
    await tester.tap(find.text('12'));
    await tester.pump();
    expect(colorOf(find.text('12')), colors.onPrimary);

    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        highlightWeekends: false,
      )),
    );
    expect(colorOf(find.text('13')), colors.onSurface);
  });

  group('multi-day event bars', () {
    testWidgets('shows multi-day event as a bar and keeps dots for single-day',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Hiring drive',
              date: DateTime(2026, 12, 8, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.teal,
            ),
            MarkdayEvent(
              title: 'OA',
              date: DateTime(2026, 12, 9, 14),
            ),
          ],
        )),
      );

      expect(find.byType(EventBar), findsOneWidget);
      expect(find.text('Hiring drive'), findsOneWidget);
      expect(find.byType(MarkerDot), findsOneWidget);
    });

    testWidgets('wraps bars across weeks and spans faded outside-month days',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Week crosser',
              date: DateTime(2026, 12, 11, 9),
              end: DateTime(2026, 12, 15, 18),
            ),
            MarkdayEvent(
              title: 'Month crosser',
              date: DateTime(2026, 12, 30, 9),
              end: DateTime(2027, 1, 2, 18),
            ),
          ],
        )),
      );

      final weekSegments = tester
          .widgetList<EventBar>(find.byType(EventBar))
          .where((b) => b.segment.event.title == 'Week crosser')
          .toList();
      expect(weekSegments.length, 2);
      expect(weekSegments[0].segment.continuesFromPrevious, isFalse);
      expect(weekSegments[0].segment.continuesToNext, isTrue);
      expect(weekSegments[1].segment.continuesFromPrevious, isTrue);
      expect(weekSegments[1].segment.continuesToNext, isFalse);

      final monthSegment = tester
          .widgetList<EventBar>(find.byType(EventBar))
          .singleWhere((b) => b.segment.event.title == 'Month crosser');
      expect(monthSegment.segment.startCol, 2);
      expect(monthSegment.segment.endCol, 5);
    });

    testWidgets(
        'keeps three overlapping bars on separate lines without jumping',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Drive A',
              date: DateTime(2026, 12, 7, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.indigo,
            ),
            MarkdayEvent(
              title: 'Drive B',
              date: DateTime(2026, 12, 7, 10),
              end: DateTime(2026, 12, 8, 18),
              color: Colors.orange,
            ),
            MarkdayEvent(
              title: 'Drive C',
              date: DateTime(2026, 12, 8, 11),
              end: DateTime(2026, 12, 11, 18),
              color: Colors.green,
            ),
          ],
        )),
      );

      final rectA = tester.getRect(find.widgetWithText(EventBar, 'Drive A'));
      final rectB = tester.getRect(find.widgetWithText(EventBar, 'Drive B'));
      final rectC = tester.getRect(find.widgetWithText(EventBar, 'Drive C'));

      expect(rectA.bottom, lessThanOrEqualTo(rectB.top));
      expect(rectB.bottom, lessThanOrEqualTo(rectC.top));
      expect(rectA.height, rectB.height);
      expect(rectB.height, rectC.height);
    });

    testWidgets('caps visible lines at 3 and shows overflow count',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            for (var i = 0; i < 5; i++)
              MarkdayEvent(
                title: 'Event $i',
                date: DateTime(2026, 12, 7, 9),
                end: DateTime(2026, 12, 9, 18),
              ),
          ],
        )),
      );

      expect(find.byType(EventBar), findsNWidgets(3));
      expect(find.text('+2'), findsNWidgets(3));
    });

    testWidgets('onDaySelected reports multi-day event on every covered day',
        (tester) async {
      final tapped = <DateTime, List<String>>{};
      final drive = MarkdayEvent(
        title: 'Hiring drive',
        date: DateTime(2026, 12, 30, 9),
        end: DateTime(2027, 1, 2, 18),
      );

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [drive],
          onDaySelected: (day, events) =>
              tapped[day] = events.map((e) => e.title).toList(),
        )),
      );

      await tester.tap(find.text('30').last);
      await tester.tap(find.text('31'));
      await tester.tap(find.text('1').last);
      await tester.tap(find.text('2').last);
      await tester.tap(find.text('3').last);

      expect(tapped, {
        DateTime(2026, 12, 30): ['Hiring drive'],
        DateTime(2026, 12, 31): ['Hiring drive'],
        DateTime(2027, 1, 1): ['Hiring drive'],
        DateTime(2027, 1, 2): ['Hiring drive'],
        DateTime(2027, 1, 3): <String>[],
      });
    });

    testWidgets('treats exact midnight end and end before start correctly',
        (tester) async {
      final tapped = <DateTime, List<String>>{};
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Until midnight',
              date: DateTime(2026, 12, 10, 9),
              end: DateTime(2026, 12, 11, 0, 0),
            ),
            MarkdayEvent(
              title: 'Invalid end',
              date: DateTime(2026, 12, 15, 10),
              end: DateTime(2026, 12, 13, 10),
            ),
          ],
          onDaySelected: (day, events) =>
              tapped[day] = events.map((e) => e.title).toList(),
        )),
      );

      expect(find.byType(EventBar), findsNothing);
      expect(find.byType(MarkerDot), findsNWidgets(2));

      await tester.tap(find.text('10'));
      await tester.tap(find.text('11'));
      await tester.tap(find.text('13'));
      await tester.tap(find.text('15'));

      expect(tapped[DateTime(2026, 12, 10)], ['Until midnight']);
      expect(tapped[DateTime(2026, 12, 11)], isEmpty);
      expect(tapped[DateTime(2026, 12, 13)], isEmpty);
      expect(tapped[DateTime(2026, 12, 15)], ['Invalid end']);
    });

    testWidgets(
        'lays out cleanly at phone width with week, month and overlapping bars',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Hiring drive',
              date: DateTime(2026, 12, 11, 9),
              end: DateTime(2026, 12, 15, 18),
              color: Colors.teal,
            ),
            MarkdayEvent(
              title: 'Winter camp',
              date: DateTime(2026, 12, 30, 9),
              end: DateTime(2027, 1, 2, 18),
              color: Colors.indigo,
            ),
            MarkdayEvent(
              title: 'Sprint A',
              date: DateTime(2026, 12, 7, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.orange,
            ),
            MarkdayEvent(
              title: 'Sprint B',
              date: DateTime(2026, 12, 7, 10),
              end: DateTime(2026, 12, 9, 18),
              color: Colors.green,
            ),
            MarkdayEvent(
              title: 'Sprint C',
              date: DateTime(2026, 12, 8, 11),
              end: DateTime(2026, 12, 11, 18),
              color: Colors.red,
            ),
          ],
        )),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(EventBar), findsNWidgets(6));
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
