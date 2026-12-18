import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/all_day_strip.dart';
import 'package:markday/src/widgets/week_bars.dart';
import 'package:markday/src/widgets/week_blocks.dart';

// Monday 14 December 2020. A week in the past, since this week opens at now.
DateTime at(int day, int hour, [int minute = 0]) =>
    DateTime(2020, 12, 14 + day, hour, minute);

Future<void> pump(
  WidgetTester tester,
  MarkdayWeekView view, {
  Size size = const Size(740, 600),
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: direction,
      child: Scaffold(body: view),
    ),
  ));
}

Finder block(String title) => find.byWidgetPredicate((widget) =>
    widget is WeekEventBlock && widget.segment.event.title == title);

/// A bar in the strip above the hours.
Finder bar(String title) => find.byWidgetPredicate(
    (widget) => widget is EventBar && widget.segment.event.title == title);

/// The whole of a bar in the strip, with what makes it tappable.
Finder stripBar(String title) => find
    .ancestor(of: bar(title), matching: find.byType(PositionedDirectional))
    .first;

ScrollPosition position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

double offset(WidgetTester tester) => position(tester).pixels;

/// Where midnight of the day shown is on the screen.
double midnight(WidgetTester tester) =>
    tester.getTopLeft(find.byType(SingleChildScrollView)).dy - offset(tester);

void main() {
  group('opens', () {
    testWidgets('at 8 in the morning in another week', (tester) async {
      await pump(tester, MarkdayWeekView(initialWeek: at(0, 0)));
      expect(offset(tester), 8 * 48);
      expect(find.byType(NowLine), findsNothing);
    });

    testWidgets('an hour before now in this week, with a line at the time',
        (tester) async {
      double hours(DateTime time) => time.hour + time.minute / 60;

      // Tall hours, so that there is room to scroll even in the evening.
      final before = DateTime.now();
      await pump(tester, const MarkdayWeekView(hourHeight: 600));
      final lowest = position(tester).maxScrollExtent;
      final expected = ((hours(before) - 1) * 600).clamp(0.0, lowest);
      // A minute is 10 pixels here.
      expect(offset(tester), closeTo(expected, 25));

      final line = tester.getCenter(find.byType(NowLine));
      expect(line.dy - midnight(tester), closeTo(hours(before) * 600, 25));
      expect(line.dx, closeTo(40 + (before.weekday - 0.5) * 100, 1));
    });

    testWidgets('no further down than the end of the day', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(initialWeek: at(0, 0), hourHeight: 30),
        size: const Size(740, 700),
      );
      expect(offset(tester), position(tester).maxScrollExtent);
      expect(offset(tester), lessThan(8 * 30));
    });
  });

  group('Today button', () {
    double hours(DateTime time) => time.hour + time.minute / 60;

    /// The header of the week with [day] in it.
    String weekOf(DateTime day, {int first = DateTime.monday}) {
      const localizations = DefaultMaterialLocalizations();
      final start =
          DateTime(day.year, day.month, day.day - (day.weekday - first) % 7);
      final end = DateTime(start.year, start.month, start.day + 6);
      return '${localizations.formatShortMonthDay(start)} – '
          '${localizations.formatShortDate(end)}';
    }

    testWidgets('looks like the one in the month header', (tester) async {
      await pump(tester, MarkdayWeekView(initialWeek: at(0, 0)));
      final button = tester.widget<IconButton>(
        find.byKey(const Key('today_button')),
      );
      expect((button.icon as Icon).icon, Icons.today);
      expect(button.tooltip, 'Today');
      expect(button.onPressed, isNotNull);
    });

    for (final first in [DateTime.monday, DateTime.sunday]) {
      testWidgets(
          'goes to this week and scrolls to now, from another week '
          '(weeks from ${first == DateTime.monday ? 'Monday' : 'Sunday'})',
          (tester) async {
        await pump(
          tester,
          MarkdayWeekView(
            initialWeek: at(0, 0),
            hourHeight: 600,
            firstDayOfWeek: first,
          ),
        );
        expect(offset(tester), 8 * 600);
        expect(find.byType(NowLine), findsNothing);

        await tester.tap(find.byTooltip('Today'));
        await tester.pump();
        final now = DateTime.now();
        expect(find.text(weekOf(now, first: first)), findsOneWidget);
        expect(find.byType(NowLine), findsOneWidget);
        final expected = ((hours(now) - 1) * 600)
            .clamp(0.0, position(tester).maxScrollExtent);
        // A minute is 10 pixels here.
        expect(offset(tester), closeTo(expected, 25));
      });
    }

    testWidgets('scrolls back to now in this week', (tester) async {
      await pump(tester, const MarkdayWeekView(hourHeight: 600));
      final start = offset(tester);
      final lowest = position(tester).maxScrollExtent;
      position(tester).jumpTo(start > lowest / 2 ? 0 : lowest);
      await tester.pump();

      await tester.tap(find.byTooltip('Today'));
      await tester.pump();
      expect(offset(tester), closeTo(start, 25));
      expect(find.text(weekOf(DateTime.now())), findsOneWidget);
    });
  });

  testWidgets('places events by day and time, and scrolls', (tester) async {
    await pump(
      tester,
      MarkdayWeekView(
        // Any date in the week will do.
        initialWeek: at(3, 12),
        events: [
          MarkdayEvent(title: 'A', date: at(1, 9), end: at(1, 10, 30)),
          MarkdayEvent(title: 'B', date: at(1, 10), end: at(1, 11)),
          MarkdayEvent(title: 'C', date: at(6, 13)),
          MarkdayEvent(title: 'next week', date: at(7, 9)),
        ],
      ),
    );

    // 40 for the hours, then 100 for each day.
    final top = midnight(tester);
    expect(tester.getRect(block('A')),
        Rect.fromLTRB(141, top + 9 * 48 + 1, 190, top + 10.5 * 48));
    expect(tester.getRect(block('B')),
        Rect.fromLTRB(191, top + 10 * 48 + 1, 240, top + 11 * 48));
    expect(tester.getRect(block('C')),
        Rect.fromLTRB(641, top + 13 * 48 + 1, 740, top + 13.25 * 48));
    expect(block('next week'), findsNothing);

    await tester.drag(find.byType(Scrollable), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(midnight(tester), lessThan(top));
  });

  testWidgets('moves between weeks and stays at the same time of day',
      (tester) async {
    await pump(
      tester,
      MarkdayWeekView(
        initialWeek: at(0, 0),
        events: [MarkdayEvent(title: 'A', date: at(7, 9))],
      ),
    );
    expect(find.text('Dec 14 – Dec 20, 2020'), findsOneWidget);
    position(tester).jumpTo(300);

    await tester.tap(find.byTooltip('Next page'));
    await tester.pump();
    expect(find.text('Dec 21 – Dec 27, 2020'), findsOneWidget);
    expect(block('A'), findsOneWidget);
    expect(offset(tester), 300);

    await tester.tap(find.byTooltip('Previous page'));
    await tester.tap(find.byTooltip('Previous page'));
    await tester.pump();
    expect(find.text('Dec 7 – Dec 13, 2020'), findsOneWidget);
    expect(block('A'), findsNothing);
  });

  testWidgets('onEventTap gets the start of the occurrence that was tapped',
      (tester) async {
    final taps = <(MarkdayEvent, DateTime)>[];
    final single =
        MarkdayEvent(title: 'single', date: at(0, 9), end: at(0, 10));
    final weekly = MarkdayEvent(
      title: 'weekly',
      date: at(-13, 9),
      end: at(-13, 10),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {DateTime.tuesday, DateTime.thursday},
      ),
    );
    final overnight =
        MarkdayEvent(title: 'overnight', date: at(4, 12), end: at(5, 10));
    await pump(
      tester,
      MarkdayWeekView(
        initialWeek: at(0, 0),
        events: [single, weekly, overnight],
        onEventTap: (event, start) => taps.add((event, start)),
      ),
    );

    await tester.tap(block('single'));
    await tester.tap(block('weekly').first);
    await tester.tap(block('weekly').last);
    // The part on Saturday, at a time that's in view.
    final saturday = tester.getRect(block('overnight').last);
    await tester.tapAt(saturday.bottomCenter - const Offset(0, 10));
    expect(taps, [
      (single, at(0, 9)),
      (weekly, at(1, 9)),
      (weekly, at(3, 9)),
      (overnight, at(4, 12)),
    ]);
  });

  group('at 360 pixels', () {
    final events = [
      MarkdayEvent(title: 'First', date: at(2, 9), end: at(2, 12)),
      MarkdayEvent(title: 'Second', date: at(2, 9, 30), end: at(2, 11)),
      MarkdayEvent(title: 'Third', date: at(2, 10), end: at(2, 11)),
      MarkdayEvent(title: 'Evening', date: at(2, 18), end: at(2, 19)),
      MarkdayEvent(title: 'Thursday', date: at(3, 9), end: at(3, 10)),
    ];

    testWidgets('shows what fits and a +N that gives the day', (tester) async {
      final taps = <(DateTime, List<MarkdayEvent>)>[];
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: events,
          onMoreTap: (day, events) => taps.add((day, events)),
        ),
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);

      expect(block('First'), findsOneWidget);
      expect(tester.getSize(block('First')).width, greaterThan(26));
      expect(block('Second'), findsNothing);
      expect(block('Third'), findsNothing);
      expect(
        tester
            .getRect(block('First'))
            .overlaps(tester.getRect(find.byType(WeekMoreBlock))),
        isFalse,
      );

      await tester.tap(find.text('+2'));
      final (day, dayEvents) = taps.single;
      expect(day, DateTime(2020, 12, 16));
      expect(dayEvents, events.take(4));
    });

    testWidgets('copes with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(
        tester,
        MarkdayWeekView(initialWeek: at(0, 0), events: events),
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('mirrors the days, hours, blocks and +N right to left',
      (tester) async {
    await pump(
      tester,
      MarkdayWeekView(
        initialWeek: at(0, 0),
        events: [
          MarkdayEvent(title: 'A', date: at(0, 9), end: at(0, 12)),
          for (final title in ['B', 'C', 'D'])
            MarkdayEvent(title: title, date: at(0, 10), end: at(0, 11)),
          MarkdayEvent(title: 'Sunday', date: at(6, 9), end: at(6, 10)),
        ],
      ),
      direction: TextDirection.rtl,
    );
    double x(Finder finder) => tester.getCenter(finder).dx;

    // The hours are on the right, then Monday, and Sunday is on the left.
    expect(x(find.text('9 AM')), greaterThan(x(find.text('14'))));
    expect(x(find.text('14')), greaterThan(x(find.text('20'))));
    expect(x(block('Sunday')), closeTo(x(find.text('20')), 1));

    // In the order they start, and then the +2.
    expect(x(block('A')), greaterThan(x(block('B'))));
    expect(x(block('B')), greaterThan(x(find.text('+2'))));
    expect(
      tester.widget<Text>(find.text('+2')).textDirection,
      TextDirection.ltr,
    );
    expect(tester.getRect(block('A')).right, closeTo(699, 0.01));

    final previous = find.byTooltip('Previous page');
    final next = find.byTooltip('Next page');
    expect(x(previous), greaterThan(x(next)));
    await tester.tap(next);
    await tester.pump();
    expect(find.text('Dec 21 – Dec 27, 2020'), findsOneWidget);
  });

  group('firstDayOfWeek', () {
    double x(WidgetTester tester, Finder finder) => tester.getCenter(finder).dx;

    // The centre of a day's column, 0 being the first: 40 for the hours, then
    // 100 for each day.
    double column(int day) => 40 + (day + 0.5) * 100;

    // The weekday letters above the days, left to right.
    List<String?> letters(WidgetTester tester) {
      final labels = find
          .byWidgetPredicate((widget) =>
              widget is Text && 'MTWFS'.contains(widget.data ?? '-'))
          .evaluate()
          .map((element) => element.widget as Text)
          .toList()
        ..sort((a, b) =>
            x(tester, find.byWidget(a)).compareTo(x(tester, find.byWidget(b))));
      return [for (final label in labels) label.data];
    }

    final events = [
      MarkdayEvent(title: 'Sunday before', date: at(-1, 9), end: at(-1, 10)),
      MarkdayEvent(title: 'Monday', date: at(0, 9), end: at(0, 10)),
      MarkdayEvent(title: 'Saturday', date: at(5, 9), end: at(5, 10)),
      MarkdayEvent(title: 'Sunday after', date: at(6, 9), end: at(6, 10)),
    ];

    testWidgets('starts weeks on Monday by default', (tester) async {
      // A Wednesday.
      await pump(
          tester, MarkdayWeekView(initialWeek: at(2, 0), events: events));

      expect(find.text('Dec 14 – Dec 20, 2020'), findsOneWidget);
      expect(x(tester, find.text('14')), column(0));
      expect(x(tester, find.text('20')), column(6));
      expect(tester.getRect(block('Monday')).left, 41);
      expect(tester.getRect(block('Sunday after')).left, 641);
      expect(block('Sunday before'), findsNothing);

      expect(letters(tester), ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
    });

    testWidgets('can start weeks on Sunday', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(2, 0),
          events: events,
          firstDayOfWeek: DateTime.sunday,
        ),
      );

      expect(find.text('Dec 13 – Dec 19, 2020'), findsOneWidget);
      expect(x(tester, find.text('13')), column(0));
      expect(x(tester, find.text('14')), column(1));
      expect(x(tester, find.text('19')), column(6));
      expect(find.text('20'), findsNothing);
      expect(tester.getRect(block('Sunday before')).left, 41);
      expect(tester.getRect(block('Monday')).left, 141);
      expect(tester.getRect(block('Saturday')).left, 641);
      expect(block('Sunday after'), findsNothing);

      expect(letters(tester), ['S', 'M', 'T', 'W', 'T', 'F', 'S']);

      // A whole week at a time, from Sunday to Saturday.
      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(find.text('Dec 20 – Dec 26, 2020'), findsOneWidget);
      expect(tester.getRect(block('Sunday after')).left, 41);

      await tester.tap(find.byTooltip('Previous page'));
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pump();
      expect(find.text('Dec 6 – Dec 12, 2020'), findsOneWidget);
    });

    testWidgets('puts a Sunday or a Saturday in the right week',
        (tester) async {
      Future<void> expectWeek(DateTime date, int first, String text) async {
        await pump(
          tester,
          MarkdayWeekView(
            // A new key, so that it opens at the date again.
            key: UniqueKey(),
            initialWeek: date,
            firstDayOfWeek: first,
          ),
        );
        expect(find.text(text), findsOneWidget);
      }

      // Sunday 20 December.
      await expectWeek(at(6, 0), DateTime.sunday, 'Dec 20 – Dec 26, 2020');
      await expectWeek(at(6, 0), DateTime.monday, 'Dec 14 – Dec 20, 2020');
      // Saturday 19 December.
      await expectWeek(at(5, 23), DateTime.sunday, 'Dec 13 – Dec 19, 2020');
      await expectWeek(at(5, 23), DateTime.saturday, 'Dec 19 – Dec 25, 2020');
      // Monday 14 December.
      await expectWeek(at(0, 0), DateTime.sunday, 'Dec 13 – Dec 19, 2020');
      await expectWeek(at(0, 0), DateTime.monday, 'Dec 14 – Dec 20, 2020');
    });

    testWidgets('marks today in its column, whichever day comes first',
        (tester) async {
      for (final first in [DateTime.monday, DateTime.sunday]) {
        final now = DateTime.now();
        await pump(
          tester,
          MarkdayWeekView(key: UniqueKey(), firstDayOfWeek: first),
        );
        final today = (now.weekday - first) % 7;
        expect(
          x(tester, find.byType(NowLine)),
          closeTo(column(today), 1),
          reason: 'first day $first',
        );
        expect(
          x(tester, find.text('${now.day}').first),
          closeTo(column(today), 1),
          reason: 'first day $first',
        );
      }
    });

    testWidgets('puts Sunday next to the hours right to left', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(2, 0),
          events: events,
          firstDayOfWeek: DateTime.sunday,
        ),
        direction: TextDirection.rtl,
      );

      // The hours are on the right, then Sunday, and Saturday is on the left.
      expect(x(tester, find.text('9 AM')),
          greaterThan(x(tester, find.text('13'))));
      expect(x(tester, find.text('13')), 740 - column(0));
      expect(x(tester, find.text('19')), 740 - column(6));
      expect(x(tester, block('Sunday before')),
          closeTo(x(tester, find.text('13')), 1));
      expect(
          x(tester, block('Saturday')), closeTo(x(tester, find.text('19')), 1));

      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(find.text('Dec 20 – Dec 26, 2020'), findsOneWidget);
    });

    testWidgets('keeps the days in view when it changes', (tester) async {
      await pump(tester, MarkdayWeekView(initialWeek: at(0, 0)));
      expect(find.text('Dec 14 – Dec 20, 2020'), findsOneWidget);

      await pump(
        tester,
        MarkdayWeekView(initialWeek: at(0, 0), firstDayOfWeek: DateTime.sunday),
      );
      expect(find.text('Dec 13 – Dec 19, 2020'), findsOneWidget);
    });

    test('must be a weekday from Monday to Sunday', () {
      expect(() => MarkdayWeekView(firstDayOfWeek: 0), throwsAssertionError);
      expect(() => MarkdayWeekView(firstDayOfWeek: 8), throwsAssertionError);
    });
  });

  testWidgets('has a default height where the height is unbounded',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [MarkdayWeekView(initialWeek: at(0, 0))]),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MarkdayWeekView)).height,
        MarkdayWeekView.defaultHeight);
  });

  testWidgets('a continuing block has square corners on that side',
      (tester) async {
    await pump(
      tester,
      MarkdayWeekView(
        initialWeek: at(0, 0),
        // Shorter than a day, so it stays in the hours.
        events: [MarkdayEvent(title: 'A', date: at(1, 22), end: at(2, 2))],
      ),
    );
    final corners = [
      for (final material in tester.widgetList<Material>(
          find.descendant(of: block('A'), matching: find.byType(Material))))
        material.borderRadius! as BorderRadius,
    ];
    expect(
      [
        for (final c in corners)
          (c.topLeft != Radius.zero, c.bottomLeft != Radius.zero),
      ],
      [(true, false), (false, true)],
    );
  });

  testWidgets('every block says its full title and time', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      MarkdayWeekView(
        initialWeek: at(0, 0),
        events: [
          MarkdayEvent(
              title: 'Online assessment', date: at(0, 9), end: at(0, 10)),
          MarkdayEvent(title: 'Deadline', date: at(1, 11)),
          MarkdayEvent(title: 'Hackathon', date: at(2, 20), end: at(3, 12)),
          for (final title in ['A', 'B', 'C'])
            MarkdayEvent(title: title, date: at(4, 9), end: at(4, 10)),
        ],
        onEventTap: (_, __) {},
      ),
      size: const Size(360, 640),
    );

    expect(
      tester.getSemantics(block('Online assessment')),
      matchesSemantics(
        label: 'Online assessment, 9:00 AM – 10:00 AM',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel('Deadline, 11:00 AM'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
          'Hackathon, Wed, Dec 16 8:00 PM – Thu, Dec 17 12:00 PM'),
      findsWidgets,
    );
    expect(
      find.bySemanticsLabel('+2\nB, 9:00 AM – 10:00 AM\nC, 9:00 AM – 10:00 AM'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('blocks too small for a title show only their colour',
      (tester) async {
    final events = [
      MarkdayEvent(title: 'A', date: at(0, 12), end: at(0, 12, 30)),
    ];
    await pump(tester, MarkdayWeekView(initialWeek: at(0, 0), events: events));
    expect(find.text('A'), findsOneWidget);

    await pump(
      tester,
      MarkdayWeekView(initialWeek: at(0, 0), events: events, hourHeight: 20),
    );
    expect(block('A'), findsOneWidget);
    expect(find.text('A'), findsNothing);
  });

  group('strip above the hours', () {
    // Saturday 12 to Sunday 20 December: all of this week, and a bit more.
    final camp = MarkdayEvent(
      title: 'Winter camp',
      date: at(-2, 9),
      end: at(6, 18),
    );
    final oaTest =
        MarkdayEvent(title: 'OA test', date: at(1, 10), end: at(1, 11));
    final interview =
        MarkdayEvent(title: 'Interview', date: at(2, 14), end: at(2, 15));

    /// The top of the hours, which the strip is above.
    double hoursTop(WidgetTester tester) =>
        tester.getTopLeft(find.byType(SingleChildScrollView)).dy;

    testWidgets('keeps a long camp out of the hours on a phone',
        (tester) async {
      final taps = <(MarkdayEvent, DateTime)>[];
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [camp, oaTest, interview],
          onEventTap: (event, start) => taps.add((event, start)),
        ),
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);

      // The other two have their day to themselves.
      expect(block('OA test'), findsOneWidget);
      expect(block('Interview'), findsOneWidget);
      expect(block('Winter camp'), findsNothing);
      expect(find.byType(WeekMoreBlock), findsNothing);
      final dayWidth = (360 - 40) / 7;
      expect(tester.getSize(block('OA test')).width, closeTo(dayWidth - 1, 1));
      expect(
          tester.getSize(block('Interview')).width, closeTo(dayWidth - 1, 1));

      // One bar over the whole week, above the hours. It goes on from last
      // week, so it starts at the edge, and ends 2 pixels before Sunday's.
      final campBar = tester.getRect(bar('Winter camp'));
      expect(campBar.left, 40);
      expect(campBar.right, 358);
      expect(campBar.bottom, lessThanOrEqualTo(hoursTop(tester)));
      expect(campBar.top,
          greaterThanOrEqualTo(tester.getBottomLeft(find.text('20')).dy));

      await tester.tap(bar('Winter camp'));
      expect(taps, [(camp, at(-2, 9))]);
    });

    testWidgets('keeps short events that go over midnight in the hours',
        (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            MarkdayEvent(title: 'Late talk', date: at(1, 22), end: at(2, 2)),
            MarkdayEvent(title: 'Day', date: at(3, 9), end: at(4, 9)),
          ],
        ),
      );
      expect(block('Late talk'), findsNWidgets(2));
      expect(bar('Late talk'), findsNothing);
      // 24 hours is enough for the strip.
      expect(bar('Day'), findsOneWidget);
      expect(block('Day'), findsNothing);
    });

    testWidgets('is not there in a week without long events', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(initialWeek: at(0, 0), events: [oaTest, interview]),
      );
      expect(find.byType(AllDayStrip), findsNothing);
    });

    testWidgets('keeps each bar on its line, and the strip grows to 4 lines',
        (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            MarkdayEvent(title: 'Mon-Wed', date: at(0, 9), end: at(2, 18)),
            MarkdayEvent(title: 'Tue-Fri', date: at(1, 9), end: at(4, 18)),
            MarkdayEvent(title: 'Thu-Sat', date: at(3, 9), end: at(5, 18)),
            camp,
          ],
        ),
      );
      double top(String title) => tester.getTopLeft(bar(title)).dy;

      // The camp starts first, so it has the top line. Thursday to Saturday
      // fits under Monday to Wednesday, after it ends.
      expect(top('Winter camp'), lessThan(top('Mon-Wed')));
      expect(top('Mon-Wed'), lessThan(top('Tue-Fri')));
      expect(top('Thu-Sat'), top('Mon-Wed'));
      expect(find.byType(WeekMoreBlock), findsNothing);
      expect(find.textContaining('+'), findsNothing);
    });

    group('on a phone', () {
      final long = [
        camp,
        MarkdayEvent(title: 'Bootcamp', date: at(0, 9), end: at(2, 18)),
        MarkdayEvent(title: 'Hackathon', date: at(1, 9), end: at(2, 9)),
      ];

      testWidgets('shows 2 lines, the second with a +N that gives the day',
          (tester) async {
        final taps = <(DateTime, List<MarkdayEvent>)>[];
        await pump(
          tester,
          MarkdayWeekView(
            initialWeek: at(0, 0),
            events: [oaTest, ...long],
            onMoreTap: (day, events) => taps.add((day, events)),
          ),
          size: const Size(360, 640),
        );
        final strip = tester.getRect(find.byType(AllDayStrip));
        expect(strip.height, 2 * (18 + 2) + 2);

        expect(bar('Winter camp'), findsOneWidget);
        expect(bar('Bootcamp'), findsNothing);
        expect(bar('Hackathon'), findsNothing);
        // Bootcamp is on Monday to Wednesday, and the hackathon on Tuesday
        // and Wednesday.
        expect(find.text('+1'), findsOneWidget);
        expect(find.text('+2'), findsNWidgets(2));
        expect(
          tester.getCenter(find.text('+1')).dx,
          closeTo(40 + (360 - 40) / 7 / 2, 1),
        );

        await tester.tap(find.text('+2').first);
        final (day, events) = taps.single;
        expect(day, DateTime(2020, 12, 15));
        // Everything on Tuesday, in the hours too, in the order given.
        expect(events, [oaTest, ...long]);
      });

      testWidgets('copes with large text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(
          tester,
          MarkdayWeekView(initialWeek: at(0, 0), events: [oaTest, ...long]),
          size: const Size(360, 640),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(bar('Winter camp')).height, greaterThan(18));
      });
    });

    testWidgets('the +N in the hours gives the events in the strip too',
        (tester) async {
      final taps = <List<MarkdayEvent>>[];
      final crowd = [
        for (final title in ['A', 'B', 'C', 'D'])
          MarkdayEvent(title: title, date: at(1, 10), end: at(1, 11)),
      ];
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [...crowd, camp],
          onMoreTap: (_, events) => taps.add(events),
        ),
        size: const Size(360, 640),
      );
      await tester.tap(find.byType(WeekMoreBlock));
      expect(taps.single, [...crowd, camp]);
    });

    testWidgets('mirrors the bars right to left', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            camp,
            MarkdayEvent(title: 'Mon-Tue', date: at(0, 9), end: at(1, 18)),
          ],
        ),
        direction: TextDirection.rtl,
      );

      // Monday is next to the hours, on the right, and Sunday on the left.
      final week = tester.getRect(bar('Winter camp'));
      expect(week.right, 700);
      expect(week.left, 2);
      final monTue = tester.getRect(bar('Mon-Tue'));
      expect(monTue.right, 698);
      expect(monTue.left, 700 - 2 * 100 + 2);
      expect(block('Mon-Tue'), findsNothing);
    });

    testWidgets('a bar says its title and dates', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [camp],
          onEventTap: (_, __) {},
        ),
      );
      expect(
        tester.getSemantics(bar('Winter camp')),
        matchesSemantics(
          label: 'Winter camp, Sat, Dec 12 9:00 AM – Sun, Dec 20 6:00 PM',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('starts the bars on the first day of the week', (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          firstDayOfWeek: DateTime.sunday,
          events: [
            MarkdayEvent(title: 'Sun-Mon', date: at(-1, 9), end: at(0, 18)),
          ],
        ),
      );
      final sunMon = tester.getRect(bar('Sun-Mon'));
      expect(sunMon.left, 42);
      expect(sunMon.right, 238);
    });
  });

  group('keyboard', () {
    /// Whether the focused widget is [finder]'s widget or inside it.
    bool focusedIn(Finder finder) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      final targets = finder.evaluate().toSet();
      if (targets.contains(focused)) return true;
      var found = false;
      focused.visitAncestorElements((element) {
        found = targets.contains(element);
        return !found;
      });
      return found;
    }

    /// Presses Tab until [finder] has the focus.
    Future<void> tabTo(WidgetTester tester, Finder finder) async {
      expect(finder, findsOneWidget);
      for (var i = 0; i < 80; i++) {
        if (focusedIn(finder)) return;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      fail('Tab never got to $finder');
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    Finder iconButton(IconData icon) => find.widgetWithIcon(IconButton, icon);

    testWidgets('reaches and presses the header buttons', (tester) async {
      await pump(tester, MarkdayWeekView(initialWeek: at(0, 0)));

      await tabTo(tester, iconButton(Icons.chevron_right));
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text('Dec 21 – Dec 27, 2020'), findsOneWidget);

      await tabTo(tester, iconButton(Icons.chevron_left));
      await press(tester, LogicalKeyboardKey.space);
      expect(find.text('Dec 14 – Dec 20, 2020'), findsOneWidget);

      await tabTo(tester, iconButton(Icons.today));
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(NowLine), findsOneWidget);
    });

    testWidgets('reaches and presses event blocks and bars', (tester) async {
      final taps = <String>[];
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            MarkdayEvent(title: 'A', date: at(1, 9), end: at(1, 10)),
            MarkdayEvent(title: 'B', date: at(3, 9), end: at(3, 10)),
            MarkdayEvent(title: 'Camp', date: at(0, 9), end: at(2, 18)),
          ],
          onEventTap: (event, _) => taps.add(event.title),
        ),
      );

      await tabTo(tester, block('A'));
      await press(tester, LogicalKeyboardKey.enter);
      await tabTo(tester, block('B'));
      await press(tester, LogicalKeyboardKey.space);
      await tabTo(tester, stripBar('Camp'));
      await press(tester, LogicalKeyboardKey.enter);
      expect(taps, ['A', 'B', 'Camp']);
    });

    testWidgets('reaches and presses both kinds of +N', (tester) async {
      final days = <DateTime>[];
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            for (final title in ['A', 'B', 'C', 'D'])
              MarkdayEvent(title: title, date: at(1, 10), end: at(1, 11)),
            for (final title in ['X', 'Y', 'Z'])
              MarkdayEvent(title: title, date: at(4, 9), end: at(5, 18)),
          ],
          onMoreTap: (day, _) => days.add(day),
        ),
        size: const Size(360, 640),
      );

      await tabTo(tester, find.byType(WeekMoreBlock));
      await press(tester, LogicalKeyboardKey.enter);
      await tabTo(
        tester,
        find.ancestor(
            of: find.text('+2').first, matching: find.byType(InkWell)),
      );
      await press(tester, LogicalKeyboardKey.space);
      expect(days, [DateTime(2020, 12, 15), DateTime(2020, 12, 18)]);
    });

    testWidgets('skips blocks and bars that do nothing when pressed',
        (tester) async {
      await pump(
        tester,
        MarkdayWeekView(
          initialWeek: at(0, 0),
          events: [
            MarkdayEvent(title: 'A', date: at(1, 9), end: at(1, 10)),
            MarkdayEvent(title: 'Camp', date: at(0, 9), end: at(2, 18)),
          ],
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focusedIn(block('A')), isFalse);
        expect(focusedIn(stripBar('Camp')), isFalse);
      }
    });
  });
}
