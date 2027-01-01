import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/date_utils.dart';
import 'package:markday/src/event_layout.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/month_grid.dart';
import 'package:markday/src/widgets/week_bars.dart';

void main() {
  Widget wrap(
    Widget child, {
    TextDirection textDirection = TextDirection.ltr,
    Brightness brightness = Brightness.light,
  }) =>
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Directionality(
          textDirection: textDirection,
          child: Scaffold(body: child),
        ),
      );

  Widget buildGrid({
    required DateTime month,
    required DateTime today,
    required List<MarkdayEvent> events,
    bool dimPastDays = true,
    int firstDayOfWeek = DateTime.monday,
    TextDirection textDirection = TextDirection.ltr,
    Brightness brightness = Brightness.light,
  }) {
    final days = monthGridDays(month, firstDayOfWeek: firstDayOfWeek);
    final gridEvents = buildGridEvents(events, days);
    return wrap(
      MonthGrid(
        month: month,
        days: days,
        today: today,
        selectedDay: null,
        eventsOn: (day) =>
            gridEvents.singleDayEventsByDay[dateOnly(day)] ?? const [],
        eventCountOn: (day) =>
            gridEvents.allEventsByDay[dateOnly(day)]?.length ?? 0,
        eventCountLabel: (count) => '$count events',
        isDayEnabled: (_) => true,
        onDayTap: (_) {},
        highlightWeekends: true,
        weekLayouts: gridEvents.weekLayouts,
        firstDayOfWeek: firstDayOfWeek,
        dimPastDays: dimPastDays,
      ),
      textDirection: textDirection,
      brightness: brightness,
    );
  }

  BoxDecoration decorationOf(WidgetTester tester, Finder barFinder) {
    final container = tester.widget<Container>(
      find.descendant(of: barFinder, matching: find.byType(Container)).first,
    );
    return container.decoration! as BoxDecoration;
  }

  List<EventBar> barsFor(WidgetTester tester, String title) => tester
      .widgetList<EventBar>(find.byType(EventBar))
      .where((bar) => bar.segment.event.title == title)
      .toList();

  Finder barFinderAt(String title, int index) => find
      .byWidgetPredicate(
        (widget) => widget is EventBar && widget.segment.event.title == title,
      )
      .at(index);

  group('dimPastDays on multi-day bars (MonthGrid with fixed today)', () {
    final month = DateTime(2026, 12);
    // Wednesday 16 December 2026.
    final today = DateTime(2026, 12, 16);

    final pastEvent = MarkdayEvent(
      title: 'Past drive',
      date: DateTime(2026, 12, 8, 9),
      end: DateTime(2026, 12, 10, 18),
      color: Colors.indigo,
    );
    final crossingEvent = MarkdayEvent(
      title: 'Crossing drive',
      date: DateTime(2026, 12, 14, 9),
      end: DateTime(2026, 12, 18, 18),
      color: Colors.teal,
    );
    final futureEvent = MarkdayEvent(
      title: 'Future drive',
      date: DateTime(2026, 12, 22, 9),
      end: DateTime(2026, 12, 24, 18),
      color: Colors.orange,
    );
    final todayStartEvent = MarkdayEvent(
      title: 'Today drive',
      date: DateTime(2026, 12, 16, 9),
      end: DateTime(2026, 12, 17, 18),
      color: Colors.purple,
    );

    testWidgets('fades past bar, splits crossing bar, leaves future/today bars',
        (tester) async {
      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        events: [pastEvent, crossingEvent, todayStartEvent, futureEvent],
      ));

      final colors =
          Theme.of(tester.element(find.byType(MonthGrid))).colorScheme;

      // 1. Past bar: single faded bar with its title once and muted text.
      final pastBars = barsFor(tester, 'Past drive');
      expect(pastBars, hasLength(1));
      expect(pastBars.single.isFaded, isTrue);
      expect(pastBars.single.showTitle, isTrue);
      expect(find.text('Past drive'), findsOneWidget);
      final pastDecoration = decorationOf(tester, barFinderAt('Past drive', 0));
      expect(pastDecoration.color, Colors.indigo.withAlpha(97));
      final pastText = tester.widget<Text>(find.text('Past drive'));
      expect(pastText.style?.color, colors.onSurface.withAlpha(97));

      // 2. Crossing bar: split seamlessly at today (col 2 in Mon-start week).
      final crossingBars = barsFor(tester, 'Crossing drive');
      expect(crossingBars, hasLength(2));
      expect(find.text('Crossing drive'), findsOneWidget);

      final pastHalf = crossingBars[0];
      final activeHalf = crossingBars[1];
      expect(pastHalf.isFaded, isTrue);
      expect(pastHalf.showTitle, isFalse);
      expect(pastHalf.segment.startCol, 0); // Mon 14 Dec
      expect(pastHalf.segment.endCol, 1); // Tue 15 Dec

      expect(activeHalf.isFaded, isFalse);
      expect(activeHalf.showTitle, isTrue);
      expect(activeHalf.segment.startCol, 2); // Wed 16 Dec (today)
      expect(activeHalf.segment.endCol, 4); // Fri 18 Dec

      final pastHalfFinder = barFinderAt('Crossing drive', 0);
      final activeHalfFinder = barFinderAt('Crossing drive', 1);
      expect(
        find.descendant(of: pastHalfFinder, matching: find.byType(Text)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: activeHalfFinder,
          matching: find.text('Crossing drive'),
        ),
        findsOneWidget,
      );

      final pastHalfRect = tester.getRect(pastHalfFinder);
      final activeHalfRect = tester.getRect(activeHalfFinder);
      expect(pastHalfRect.top, activeHalfRect.top);
      expect(pastHalfRect.height, activeHalfRect.height);
      expect(pastHalfRect.right, closeTo(activeHalfRect.left, 0.01));

      final pastHalfDec = decorationOf(tester, pastHalfFinder);
      final activeHalfDec = decorationOf(tester, activeHalfFinder);
      expect(pastHalfDec.color, Colors.teal.withAlpha(97));
      expect(activeHalfDec.color, Colors.teal);
      expect(
        pastHalfDec.borderRadius,
        const BorderRadiusDirectional.horizontal(
          start: Radius.circular(4),
          end: Radius.zero,
        ),
      );
      expect(
        activeHalfDec.borderRadius,
        const BorderRadiusDirectional.horizontal(
          start: Radius.zero,
          end: Radius.circular(4),
        ),
      );

      // 3. Today-starting bar: single unfaded bar.
      final todayBars = barsFor(tester, 'Today drive');
      expect(todayBars, hasLength(1));
      expect(todayBars.single.isFaded, isFalse);
      expect(
        decorationOf(tester, barFinderAt('Today drive', 0)).color,
        Colors.purple,
      );
      expect(find.text('Today drive'), findsOneWidget);

      // 4. Future bar: single unfaded bar.
      final futureBars = barsFor(tester, 'Future drive');
      expect(futureBars, hasLength(1));
      expect(futureBars.single.isFaded, isFalse);
      expect(
        decorationOf(tester, barFinderAt('Future drive', 0)).color,
        ensureVisibleColor(Colors.orange, colors.surface),
      );
      expect(find.text('Future drive'), findsOneWidget);
    });

    testWidgets('changes nothing when dimPastDays is off', (tester) async {
      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        dimPastDays: false,
        events: [pastEvent, crossingEvent, futureEvent],
      ));

      final colors =
          Theme.of(tester.element(find.byType(MonthGrid))).colorScheme;
      for (final (title, color) in [
        ('Past drive', Colors.indigo),
        ('Crossing drive', Colors.teal),
        ('Future drive', Colors.orange),
      ]) {
        final bars = barsFor(tester, title);
        expect(bars, hasLength(1));
        expect(bars.single.isFaded, isFalse);
        expect(bars.single.showTitle, isTrue);
        expect(
          decorationOf(tester, barFinderAt(title, 0)).color,
          ensureVisibleColor(color, colors.surface),
        );
      }
    });

    testWidgets('splits cleanly with a 1-column active tail and long title',
        (tester) async {
      final endingToday = MarkdayEvent(
        title: 'Very long placement drive title ending today',
        date: DateTime(2026, 12, 14, 9),
        end: DateTime(2026, 12, 16, 18),
        color: Colors.red,
      );

      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        events: [endingToday],
      ));

      expect(tester.takeException(), isNull);
      final bars = barsFor(tester, endingToday.title);
      expect(bars, hasLength(2));
      expect(bars[0].segment.startCol, 0);
      expect(bars[0].segment.endCol, 1);
      expect(bars[0].isFaded, isTrue);
      expect(bars[0].showTitle, isFalse);
      expect(bars[1].segment.startCol, 2);
      expect(bars[1].segment.endCol, 2);
      expect(bars[1].isFaded, isFalse);
      expect(bars[1].showTitle, isTrue);
      expect(find.text(endingToday.title), findsOneWidget);
    });

    testWidgets('preserves flat outer edges for week-wrapping crossing bars',
        (tester) async {
      // Runs Sat 12 Dec -> Tue 22 Dec; crosses today (Wed 16 Dec) in the
      // middle week (Mon 14 Dec .. Sun 20 Dec).
      final multiWeek = MarkdayEvent(
        title: 'Multi week',
        date: DateTime(2026, 12, 12, 9),
        end: DateTime(2026, 12, 22, 18),
        color: Colors.blue,
      );

      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        events: [multiWeek],
      ));

      final bars = barsFor(tester, 'Multi week');
      // Week 1 (Sat-Sun): 1 faded bar
      // Week 2 (Mon-Tue | Wed-Sun): 2 split bars (faded + active)
      // Week 3 (Mon-Tue): 1 active bar
      expect(bars, hasLength(4));
      expect(bars[0].isFaded, isTrue);
      expect(bars[0].showTitle, isTrue);
      expect(bars[0].segment.continuesToNext, isTrue);

      // Week 2 past half: flat on both outer start and inner seam.
      expect(bars[1].isFaded, isTrue);
      expect(bars[1].showTitle, isFalse);
      expect(bars[1].segment.continuesFromPrevious, isTrue);
      expect(bars[1].segment.continuesToNext, isTrue);
      expect(
        decorationOf(tester, barFinderAt('Multi week', 1)).borderRadius,
        const BorderRadiusDirectional.horizontal(
          start: Radius.zero,
          end: Radius.zero,
        ),
      );

      // Week 2 active half: flat on both inner seam and outer end.
      expect(bars[2].isFaded, isFalse);
      expect(bars[2].showTitle, isTrue);
      expect(bars[2].segment.continuesFromPrevious, isTrue);
      expect(bars[2].segment.continuesToNext, isTrue);
      expect(
        decorationOf(tester, barFinderAt('Multi week', 2)).borderRadius,
        const BorderRadiusDirectional.horizontal(
          start: Radius.zero,
          end: Radius.zero,
        ),
      );

      // Week 3 active bar.
      expect(bars[3].isFaded, isFalse);
      expect(bars[3].showTitle, isTrue);
      expect(bars[3].segment.continuesFromPrevious, isTrue);
      expect(bars[3].segment.continuesToNext, isFalse);
    });

    testWidgets('uses readable muted text in dark theme too', (tester) async {
      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        brightness: Brightness.dark,
        events: [pastEvent],
      ));

      final colors =
          Theme.of(tester.element(find.byType(MonthGrid))).colorScheme;
      final pastText = tester.widget<Text>(find.text('Past drive'));
      expect(pastText.style?.color, colors.onSurface.withAlpha(97));
      expect(
        decorationOf(tester, barFinderAt('Past drive', 0)).color,
        ensureVisibleColor(Colors.indigo, colors.surface).withAlpha(97),
      );
    });

    testWidgets('splits at today regardless of firstDayOfWeek', (tester) async {
      final daysBefore = [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 15),
      ];
      final daysOnOrAfter = [
        DateTime(2026, 12, 16),
        DateTime(2026, 12, 17),
        DateTime(2026, 12, 18),
      ];

      for (var firstDay = DateTime.monday;
          firstDay <= DateTime.sunday;
          firstDay++) {
        await tester.pumpWidget(buildGrid(
          month: month,
          today: today,
          firstDayOfWeek: firstDay,
          events: [crossingEvent],
        ));

        final bars = barsFor(tester, 'Crossing drive');
        final pastBars = bars.where((b) => b.isFaded).toList();
        final activeBars = bars.where((b) => !b.isFaded).toList();
        final coveredPast = pastBars.fold<int>(
            0, (sum, b) => sum + b.segment.endCol - b.segment.startCol + 1);
        final coveredActive = activeBars.fold<int>(
            0, (sum, b) => sum + b.segment.endCol - b.segment.startCol + 1);

        expect(
          coveredPast,
          daysBefore.length,
          reason: 'firstDayOfWeek=$firstDay should fade Dec 14-15',
        );
        expect(
          coveredActive,
          daysOnOrAfter.length,
          reason: 'firstDayOfWeek=$firstDay should keep Dec 16-18 unfaded',
        );
        // Active part shows the title; faded part inside a split week does not.
        for (final active in activeBars) {
          expect(active.showTitle, isTrue);
          expect(
            pastBars.where((p) =>
                p.segment.line == active.segment.line &&
                p.segment.endCol + 1 == active.segment.startCol &&
                p.showTitle),
            isEmpty,
          );
        }
      }
    });

    testWidgets('fades fallback theme color when event color is null',
        (tester) async {
      final noColorPast = MarkdayEvent(
        title: 'Default past',
        date: DateTime(2026, 12, 8, 9),
        end: DateTime(2026, 12, 10, 18),
      );
      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        events: [noColorPast],
      ));

      final colors =
          Theme.of(tester.element(find.byType(MonthGrid))).colorScheme;
      expect(
        decorationOf(tester, barFinderAt('Default past', 0)).color,
        colors.primary.withAlpha(97),
      );
      expect(
        tester.widget<Text>(find.text('Default past')).style?.color,
        colors.onSurface.withAlpha(97),
      );
    });

    testWidgets('mirrors split crossing bar properly in RTL layout',
        (tester) async {
      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        textDirection: TextDirection.rtl,
        events: [crossingEvent],
      ));

      final bars = barsFor(tester, 'Crossing drive');
      expect(bars, hasLength(2));
      expect(bars[0].isFaded, isTrue);
      expect(bars[0].showTitle, isFalse);
      expect(bars[1].isFaded, isFalse);
      expect(bars[1].showTitle, isTrue);
      expect(find.text('Crossing drive'), findsOneWidget);

      final pastRect = tester.getRect(barFinderAt('Crossing drive', 0));
      final activeRect = tester.getRect(barFinderAt('Crossing drive', 1));
      final tueX = tester.getCenter(find.text('15')).dx;
      final wedX = tester.getCenter(find.text('16')).dx;

      // In RTL, earlier days (past half) are on the right of later days.
      expect(pastRect.center.dx, greaterThan(activeRect.center.dx));
      expect(pastRect.left, closeTo(activeRect.right, 0.01));
      expect(pastRect.left, lessThan(tueX));
      expect(activeRect.right, greaterThan(wedX));
    });

    testWidgets('fades +N overflow count only on past columns', (tester) async {
      final events = [
        for (var i = 0; i < 5; i++)
          MarkdayEvent(
            title: 'Overflow $i',
            date: DateTime(2026, 12, 14, 9),
            end: DateTime(2026, 12, 18, 18),
          ),
      ];

      await tester.pumpWidget(buildGrid(
        month: month,
        today: today,
        events: events,
      ));

      final colors =
          Theme.of(tester.element(find.byType(MonthGrid))).colorScheme;
      final overflowTexts = tester.widgetList<Text>(find.text('+2')).toList();
      expect(overflowTexts, hasLength(5));
      // Mon 14 & Tue 15 are past; Wed 16, Thu 17, Fri 18 are today/future.
      expect(
          overflowTexts[0].style?.color, colors.onSurfaceVariant.withAlpha(97));
      expect(
          overflowTexts[1].style?.color, colors.onSurfaceVariant.withAlpha(97));
      expect(overflowTexts[2].style?.color, colors.onSurfaceVariant);
      expect(overflowTexts[3].style?.color, colors.onSurfaceVariant);
      expect(overflowTexts[4].style?.color, colors.onSurfaceVariant);
    });
  });

  group('dimPastDays on multi-day bars (MarkdayCalendar)', () {
    final pastEvent = MarkdayEvent(
      title: 'Old drive',
      date: DateTime(2020, 1, 13, 9),
      end: DateTime(2020, 1, 15, 18),
      color: Colors.indigo,
    );
    final futureEvent = MarkdayEvent(
      title: 'New drive',
      date: DateTime(2100, 1, 11, 9),
      end: DateTime(2100, 1, 13, 18),
      color: Colors.teal,
    );

    testWidgets('leaves past bar unfaded by default', (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2020, 1),
        events: [pastEvent],
      )));

      expect(
        decorationOf(tester, barFinderAt('Old drive', 0)).color,
        Colors.indigo,
      );
      expect(barsFor(tester, 'Old drive').single.isFaded, isFalse);
    });

    testWidgets('fades past bar when on', (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2020, 1),
        dimPastDays: true,
        events: [pastEvent],
      )));

      expect(
        decorationOf(tester, barFinderAt('Old drive', 0)).color,
        Colors.indigo.withAlpha(97),
      );
      expect(barsFor(tester, 'Old drive').single.isFaded, isTrue);
    });

    testWidgets('leaves future bar unfaded when on', (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2100, 1),
        dimPastDays: true,
        events: [futureEvent],
      )));

      expect(
        decorationOf(tester, barFinderAt('New drive', 0)).color,
        Colors.teal,
      );
      expect(barsFor(tester, 'New drive').single.isFaded, isFalse);
    });

    testWidgets('splits a bar crossing today end-to-end', (tester) async {
      final now = dateOnly(DateTime.now());
      // Place today at column 3 so yesterday (col 2), today (col 3), and
      // tomorrow (col 4) always share the same week row on any date.
      final firstDay = ((now.weekday - 1 - 3) % 7) + 1;
      final crossing = MarkdayEvent(
        title: 'Live drive',
        date: DateTime(now.year, now.month, now.day - 1, 9),
        end: DateTime(now.year, now.month, now.day + 1, 18),
        color: Colors.teal,
      );

      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(now.year, now.month),
        firstDayOfWeek: firstDay,
        dimPastDays: true,
        events: [crossing],
      )));

      final bars = barsFor(tester, 'Live drive');
      expect(bars, hasLength(2));
      expect(bars[0].isFaded, isTrue);
      expect(bars[0].showTitle, isFalse);
      expect(bars[0].segment.startCol, 2);
      expect(bars[0].segment.endCol, 2);
      expect(bars[1].isFaded, isFalse);
      expect(bars[1].showTitle, isTrue);
      expect(bars[1].segment.startCol, 3);
      expect(bars[1].segment.endCol, 4);
      expect(find.text('Live drive'), findsOneWidget);
    });
  });
}
