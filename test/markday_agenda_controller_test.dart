import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/day_change.dart';
import 'package:markday/src/material.dart';

final start = DateTime(2027, 1, 1);

/// Days in January to June 2027 with one to three events each, so the days
/// have different heights. Every other day has no events.
final eventDays = [
  for (var month = 1; month <= 6; month++)
    for (final day in [2, 5, 9, 13, 17, 21, 26]) DateTime(2027, month, day),
];

List<MarkdayEvent> buildEvents() => [
      for (final (i, day) in eventDays.indexed)
        for (var n = 0; n <= i % 3; n++)
          MarkdayEvent(
            title: 'Event ${day.month}/${day.day} #$n',
            date: DateTime(day.year, day.month, day.day, 9 + n),
          ),
    ];

String heading(DateTime day) =>
    const DefaultMaterialLocalizations().formatFullDate(day);

class _Host extends StatelessWidget {
  const _Host({
    required this.controller,
    this.onDaySelected,
    this.format = MarkdayFormat.month,
  });

  final MarkdayController? controller;
  final MarkdayFormat format;
  final void Function(DateTime, List<MarkdayEvent>)? onDaySelected;

  @override
  Widget build(BuildContext context) {
    final events = buildEvents();
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            MarkdayCalendar(
              events: events,
              controller: controller,
              format: format,
              onDaySelected: onDaySelected,
            ),
            Expanded(
              child: MarkdayAgenda(
                events: events,
                startDate: start,
                controller: controller,
                padding: const EdgeInsets.only(bottom: 40),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Distance from the top of the agenda to the heading of [day].
double offsetFromTop(WidgetTester tester, DateTime day) =>
    tester.getTopLeft(find.text(heading(day), skipOffstage: false)).dy -
    tester.getTopLeft(find.byType(MarkdayAgenda)).dy;

void main() {
  late MarkdayController controller;

  /// Every month the controller showed, in order, without repeats.
  late List<DateTime> months;

  setUp(() {
    controller = MarkdayController(initialMonth: start);
    months = [];
    var shown = controller.month;
    controller.addListener(() {
      if (controller.month == shown) return;
      shown = controller.month;
      months.add(shown);
    });
  });

  tearDown(() => controller.dispose());

  Future<void> pumpHost(WidgetTester tester, {List<DateTime>? selected}) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_Host(
      controller: controller,
      onDaySelected: (day, _) => selected?.add(day),
    ));
  }

  testWidgets('tapping a day scrolls the agenda to it', (tester) async {
    final selected = <DateTime>[];
    await pumpHost(tester, selected: selected);
    expect(offsetFromTop(tester, DateTime(2027, 1, 2)), 0);

    await tester.tap(find.text('17'));
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 1, 17)), closeTo(0, 0.5));
    expect(selected, [DateTime(2027, 1, 17)]);
  });

  testWidgets('tapping a day without events scrolls to the next one',
      (tester) async {
    await pumpHost(tester);

    // January 28 has no events; the next day with events is February 2.
    // December 28 is in the grid too, before it.
    await tester.tap(find.text('28').last);
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 2, 2)), closeTo(0, 0.5));
    // The calendar stays on the tapped day's month.
    expect(controller.month, DateTime(2027, 1));
    expect(controller.selectedDay, DateTime(2027, 1, 28));
  });

  testWidgets('selecting a day months away jumps straight to it',
      (tester) async {
    await pumpHost(tester);

    controller.selectDay(DateTime(2027, 5, 13));
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 5, 13)), closeTo(0, 0.5));
    // The calendar went straight to May, not through the months in between.
    expect(months, [DateTime(2027, 5)]);

    // And back again.
    controller.selectDay(DateTime(2027, 2, 9));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 2, 9)), closeTo(0, 0.5));
    expect(months, [DateTime(2027, 5), DateTime(2027, 2)]);

    // The days before it can still be scrolled to.
    await tester.fling(find.byType(MarkdayAgenda), const Offset(0, 3000), 5000);
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 1, 2)), closeTo(0, 0.5));
  });

  testWidgets('a short animated scroll does not move the calendar',
      (tester) async {
    await pumpHost(tester);

    // Built already, so the agenda animates instead of jumping.
    expect(find.text(heading(DateTime(2027, 1, 9))), findsOneWidget);
    controller.selectDay(DateTime(2027, 1, 9));
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 1, 9)), closeTo(0, 0.5));
    expect(months, isEmpty);
  });

  testWidgets('a day before the first day scrolls to the top', (tester) async {
    await pumpHost(tester);
    controller.selectDay(DateTime(2027, 4, 5));
    await tester.pumpAndSettle();

    controller.selectDay(DateTime(2026, 12, 20));
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 1, 2)), closeTo(0, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a day after the last day scrolls to the end without a gap',
      (tester) async {
    await pumpHost(tester);
    final lastTile = find.ancestor(
      of: find.text('Event 6/26 #2', skipOffstage: false),
      matching: find.byType(ListTile),
    );
    // The last tile ends just above the agenda's bottom padding.
    double gapUnderLastTile() =>
        tester.getBottomLeft(find.byType(MarkdayAgenda)).dy -
        tester.getBottomLeft(lastTile).dy;

    // Far away, so the agenda jumps.
    controller.selectDay(DateTime(2027, 9, 1));
    await tester.pumpAndSettle();
    expect(gapUnderLastTile(), closeTo(40, 0.5));

    // There's nothing further to scroll to.
    await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(gapUnderLastTile(), closeTo(40, 0.5));

    // Close by, so the agenda animates.
    controller.selectDay(DateTime(2027, 6, 17));
    await tester.pumpAndSettle();
    controller.selectDay(DateTime(2027, 7, 1));
    await tester.pumpAndSettle();
    expect(gapUnderLastTile(), closeTo(40, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only a new selected day scrolls the agenda', (tester) async {
    await pumpHost(tester);
    controller.selectDay(DateTime(2027, 3, 5));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -150));
    await tester.pumpAndSettle();
    final scrolled = offsetFromTop(tester, DateTime(2027, 3, 5));
    expect(scrolled, lessThan(-100));

    // Changing the month in the calendar leaves the agenda where it is.
    controller.nextMonth();
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 3, 5)), scrolled);

    // So does selecting the day that is already selected.
    controller.selectDay(DateTime(2027, 3, 5));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 3, 5)), scrolled);

    // After clearing it, selecting it is a change again.
    controller.clearSelection();
    await tester.pumpAndSettle();
    controller.selectDay(DateTime(2027, 3, 5));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 3, 5)), closeTo(0, 0.5));
  });

  testWidgets(
      'scrolling the agenda shows the month at the top without selecting',
      (tester) async {
    final selected = <DateTime>[];
    await pumpHost(tester, selected: selected);
    await tester.tap(find.text('26'));
    await tester.pumpAndSettle();
    expect(selected, [DateTime(2027, 1, 26)]);

    // Scroll February's first days to the top.
    final distance = offsetFromTop(tester, DateTime(2027, 2, 5));
    await tester.drag(
      find.byType(MarkdayAgenda),
      Offset(0, -distance),
      touchSlopY: 0,
    );
    await tester.pumpAndSettle();

    expect(controller.month, DateTime(2027, 2));
    expect(find.text('February 2027'), findsOneWidget);
    expect(controller.selectedDay, DateTime(2027, 1, 26));
    expect(selected, [DateTime(2027, 1, 26)]);

    // Then back up into January.
    await tester.drag(find.byType(MarkdayAgenda), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2027, 1));
    expect(selected, [DateTime(2027, 1, 26)]);
  });

  testWidgets('scrolling the agenda shows the top day in week format',
      (tester) async {
    final selected = DateTime(2027, 1, 2);
    controller.selectDay(selected);
    await tester.pumpWidget(
      _Host(controller: controller, format: MarkdayFormat.week),
    );
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));

    final target = DateTime(2027, 1, 9);
    await tester.drag(
      find.byType(MarkdayAgenda),
      Offset(0, -offsetFromTop(tester, target)),
      touchSlopY: 0,
    );
    await tester.pumpAndSettle();

    expect(controller.weekStart, DateTime(2027, 1, 4));
    expect(controller.weekFocus, target);
    expect(controller.selectedDay, selected);
  });

  testWidgets('swapping, removing and disposing the controller',
      (tester) async {
    final first = _CountingController();
    final second = _CountingController();
    Widget agenda(MarkdayController? controller) => MaterialApp(
          home: Scaffold(
            body: MarkdayAgenda(
              events: buildEvents(),
              startDate: start,
              controller: controller,
            ),
          ),
        );

    await tester.pumpWidget(agenda(first));
    expect(first.listeners, 1);

    await tester.pumpWidget(agenda(second));
    expect(first.listeners, 0);
    expect(second.listeners, 1);

    // Selecting with the old controller does nothing.
    first.selectDay(DateTime(2027, 4, 5));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 1, 2)), 0);

    await tester.pumpWidget(agenda(null));
    expect(second.listeners, 0);
    expect(find.byType(ListView), findsOneWidget);

    await tester.pumpWidget(agenda(second));
    expect(second.listeners, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(second.listeners, 0);

    // Disposing a controller while the agenda uses it doesn't crash.
    await tester.pumpWidget(agenda(first));
    first.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    second.dispose();
  });

  testWidgets('starts at the selected day', (tester) async {
    controller.selectDay(DateTime(2027, 3, 9));
    months.clear();
    await pumpHost(tester);
    await tester.pumpAndSettle();

    expect(offsetFromTop(tester, DateTime(2027, 3, 9)), closeTo(0, 0.5));
    expect(months, isEmpty);
  });

  testWidgets('in range mode it follows the first day of the range',
      (tester) async {
    await pumpHost(tester);

    controller.selectRange(DateTime(2027, 3, 9));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 3, 9)), closeTo(0, 0.5));

    // Picking the last day leaves the agenda where it is.
    controller.selectRange(DateTime(2027, 3, 9), DateTime(2027, 3, 21));
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 3, 9)), closeTo(0, 0.5));

    // A range picked backwards starts at the earlier day.
    controller.selectRange(DateTime(2027, 4, 17), DateTime(2027, 2, 13));
    await tester.pumpAndSettle();
    expect(controller.rangeStart, DateTime(2027, 2, 13));
    expect(offsetFromTop(tester, DateTime(2027, 2, 13)), closeTo(0, 0.5));

    // Clearing the range doesn't move it either.
    controller.clearSelection();
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, DateTime(2027, 2, 13)), closeTo(0, 0.5));
  });

  group('when the events are replaced', () {
    final may13 = DateTime(2027, 5, 13);

    Future<void> pumpAgenda(WidgetTester tester, List<MarkdayEvent> events) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: MarkdayAgenda(
              events: events,
              startDate: start,
              controller: controller,
            ),
          ),
        ));

    testWidgets('clearing them during a jump finishes it once they are back',
        (tester) async {
      await pumpAgenda(tester, buildEvents());
      controller.selectDay(may13);
      await pumpAgenda(tester, const []);
      await tester.pumpAndSettle();
      expect(find.text('No upcoming events.'), findsOneWidget);

      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));
      expect(months, [DateTime(2027, 5)]);
    });

    testWidgets('clearing them during a short scroll finishes it too',
        (tester) async {
      await pumpAgenda(tester, buildEvents());
      controller.selectDay(DateTime(2027, 1, 9));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await pumpAgenda(tester, const []);
      await tester.pumpAndSettle();

      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, DateTime(2027, 1, 9)), closeTo(0, 0.5));
    });

    testWidgets('clearing them after a scroll has finished keeps the place',
        (tester) async {
      final jan5 = DateTime(2027, 1, 5);
      await pumpAgenda(tester, buildEvents());
      controller.selectDay(jan5);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      final before = offsetFromTop(tester, jan5);

      await pumpAgenda(tester, const []);
      await tester.pumpAndSettle();
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, jan5), closeTo(before, 0.5));
      expect(before, closeTo(0, 0.5));
    });

    for (final selected in [null, may13, eventDays.last]) {
      testWidgets('keeps the place scrolled to by hand, $selected selected',
          (tester) async {
        await pumpAgenda(tester, buildEvents());
        if (selected != null) controller.selectDay(selected);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(MarkdayAgenda),
            Offset(0, selected == eventDays.last ? 330 : -330));
        await tester.pumpAndSettle();
        final before = {
          for (final day in eventDays)
            if (find.byKey(ValueKey(day)).evaluate().isNotEmpty)
              day: offsetFromTop(tester, day),
        };
        final monthsBefore = [...months];

        // Twice, the second time without waiting for the return to finish.
        await pumpAgenda(tester, const []);
        await pumpAgenda(tester, buildEvents());
        await pumpAgenda(tester, const []);
        await pumpAgenda(tester, buildEvents());
        await tester.pumpAndSettle();
        for (final MapEntry(key: day, value: y) in before.entries) {
          if (y > -100 && y < 500) {
            expect(offsetFromTop(tester, day), closeTo(y, 0.5));
          }
        }
        expect(months, monthsBefore);
      });
    }

    testWidgets('an agenda left at the start shows earlier days that load',
        (tester) async {
      await pumpAgenda(tester, buildEvents().skip(3).toList());
      await pumpAgenda(tester, const []);
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, eventDays.first), closeTo(0, 0.5));
    });

    testWidgets('a day selected while there are none is shown once they load',
        (tester) async {
      await pumpAgenda(tester, const []);
      controller.selectDay(DateTime(2027, 3, 13));
      controller.selectDay(may13);
      await tester.pumpAndSettle();

      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));
      expect(months.last, DateTime(2027, 5));
    });

    testWidgets('a selection cleared before they load is not followed',
        (tester) async {
      await pumpAgenda(tester, const []);
      controller.selectDay(may13);
      controller.clearSelection();
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, eventDays.first), closeTo(0, 0.5));
    });

    testWidgets('a selection in a controller since replaced is not followed',
        (tester) async {
      final old = MarkdayController(initialMonth: start);
      addTearDown(old.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: MarkdayAgenda(
            events: const [],
            startDate: start,
            controller: old,
          ),
        ),
      ));
      old.selectDay(may13);

      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, eventDays.first), closeTo(0, 0.5));
    });

    testWidgets('a controller replaced as they are cleared starts at the top',
        (tester) async {
      final old = MarkdayController(initialMonth: start);
      addTearDown(old.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: MarkdayAgenda(
            events: buildEvents(),
            startDate: start,
            controller: old,
          ),
        ),
      ));
      old.selectDay(may13);
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));

      await pumpAgenda(tester, const []);
      await tester.pumpAndSettle();
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, eventDays.first), closeTo(0, 0.5));
      expect(months, isEmpty);
    });

    testWidgets('the first frame with them back is already at the same place',
        (tester) async {
      await pumpAgenda(tester, buildEvents());
      controller.selectDay(may13);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -40));
      await tester.pumpAndSettle();
      final before = offsetFromTop(tester, may13);
      expect(before, lessThan(-10));

      // Twice, as the second time the scroll position is no longer the first.
      for (var i = 0; i < 2; i++) {
        await pumpAgenda(tester, const []);
        await pumpAgenda(tester, buildEvents());
        for (var frame = 0; frame < 4; frame++) {
          expect(offsetFromTop(tester, may13), closeTo(before, 0.5),
              reason: 'reload $i, frame $frame');
          await tester.pump();
        }
      }

      // Scrolling still moves the calendar.
      await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(months.last, DateTime(2027, 6));
    });

    testWidgets('an offset saved for the page does not replace the place',
        (tester) async {
      Future<void> pumpKept(List<MarkdayEvent> events) =>
          tester.pumpWidget(MaterialApp(
            home: Scaffold(
              body: MarkdayAgenda(
                key: const PageStorageKey('agenda'),
                events: events,
                startDate: start,
                controller: controller,
              ),
            ),
          ));

      await pumpKept(buildEvents());
      await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -900));
      await tester.pumpAndSettle();
      final shown = eventDays.firstWhere((day) =>
          find.text(heading(day)).evaluate().isNotEmpty &&
          offsetFromTop(tester, day) > 0);
      final before = offsetFromTop(tester, shown);

      await pumpKept(const []);
      await pumpKept(buildEvents());
      expect(offsetFromTop(tester, shown), closeTo(before, 0.5));
    });

    testWidgets('they can go away and come back between two frames',
        (tester) async {
      var now = DateTime(2027, 1, 1, 23, 59, 59, 900);
      currentTime = () => now;
      addTearDown(() => currentTime = DateTime.now);
      var events = [
        for (var i = 0; i < 30; i++)
          MarkdayEvent(title: 'Today $i', date: DateTime(2027, 1, 1, 9, i)),
      ];
      late StateSetter update;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(builder: (context, setState) {
            update = setState;
            return MarkdayAgenda(events: events, controller: controller);
          }),
        ),
      ));
      controller.selectDay(may13);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      // Midnight takes today's events away, and new ones load before the next
      // frame, so the list is never taken off the screen.
      now = DateTime(2027, 1, 2);
      Timer(const Duration(milliseconds: 10),
          () => update(() => events = buildEvents()));
      await tester.pump(const Duration(milliseconds: 10));
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));
    });

    testWidgets('a jump that midnight interrupts finishes once they are back',
        (tester) async {
      var now = DateTime(2027, 1, 1, 23, 59, 59, 900);
      currentTime = () => now;
      addTearDown(() => currentTime = DateTime.now);
      Future<void> pumpToday(List<MarkdayEvent> events) =>
          tester.pumpWidget(MaterialApp(
            home: Scaffold(
              body: MarkdayAgenda(events: events, controller: controller),
            ),
          ));

      // Only today has events, so none are left after midnight.
      await pumpToday([
        for (var i = 0; i < 30; i++)
          MarkdayEvent(title: 'Today $i', date: DateTime(2027, 1, 1, 9, i)),
      ]);
      controller.selectDay(may13);
      await tester.pump();
      now = DateTime(2027, 1, 2);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('No upcoming events.'), findsOneWidget);

      await pumpToday(buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, may13), closeTo(0, 0.5));
    });

    testWidgets('a refresh after the jump keeps the scroll position',
        (tester) async {
      await pumpAgenda(tester, const []);
      controller.selectDay(may13);
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();

      await tester.drag(find.byType(MarkdayAgenda), const Offset(0, -300));
      await tester.pumpAndSettle();
      final before = offsetFromTop(tester, DateTime(2027, 5, 21));
      await pumpAgenda(tester, buildEvents());
      await tester.pumpAndSettle();
      expect(offsetFromTop(tester, DateTime(2027, 5, 21)), before);
    });
  });

  testWidgets('shows the month of the day at the top after a jump',
      (tester) async {
    final feb1 = DateTime(2027, 2, 1);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MarkdayAgenda(
          events: [
            for (var i = 0; i < 60; i++)
              // 1 February is taller than the day before it.
              for (var n = 0; n < (i == 31 ? 5 : 1); n++)
                MarkdayEvent(
                  title: 'Event $i #$n',
                  date: DateTime(2027, 1, 1 + i, 9 + n),
                ),
          ],
          startDate: start,
          controller: controller,
        ),
      ),
    ));
    controller.selectDay(feb1);
    await tester.pumpAndSettle();
    expect(offsetFromTop(tester, feb1), closeTo(0, 0.5));

    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    // Far into 1 February, then in the gap above it, which is still January's.
    for (final (offset, month) in [(250.0, 2), (-8.0, 1), (8.0, 2)]) {
      position.jumpTo(offset);
      await tester.pumpAndSettle();
      expect(controller.month, DateTime(2027, month), reason: 'at $offset');
    }
  });

  testWidgets('scrolls only the agenda, not a scroll view around it',
      (tester) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final page = ScrollController();
    addTearDown(page.dispose);
    final events = buildEvents();

    // Like the example app: the calendar scrolls away with the page.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          controller: page,
          slivers: [
            SliverToBoxAdapter(
              child: MarkdayCalendar(events: events, controller: controller),
            ),
            SliverFillRemaining(
              child: MarkdayAgenda(
                events: events,
                startDate: start,
                controller: controller,
              ),
            ),
          ],
        ),
      ),
    ));

    // Built already, so the agenda animates to it.
    expect(find.text(heading(DateTime(2027, 1, 5))), findsOneWidget);
    controller.selectDay(DateTime(2027, 1, 5));
    await tester.pumpAndSettle();

    expect(page.offset, 0);
    expect(offsetFromTop(tester, DateTime(2027, 1, 5)), closeTo(0, 0.5));
  });
}

class _CountingController extends MarkdayController {
  _CountingController() : super(initialMonth: start);

  int listeners = 0;

  @override
  void addListener(VoidCallback listener) {
    listeners++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listeners--;
    super.removeListener(listener);
  }
}
