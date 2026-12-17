import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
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
        events: [MarkdayEvent(title: 'A', date: at(1, 20), end: at(3, 10))],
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
      [(true, false), (false, false), (false, true)],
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
}
