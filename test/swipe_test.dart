import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';

Widget wrap(
  Widget child, {
  TextDirection textDirection = TextDirection.ltr,
  bool disableAnimations = false,
}) =>
    MaterialApp(
      home: Directionality(
        textDirection: textDirection,
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: disableAnimations),
            child: Scaffold(body: child),
          ),
        ),
      ),
    );

/// Counts how often [controller] tells its listeners about a change.
int Function() countUpdates(MarkdayController controller) {
  var updates = 0;
  controller.addListener(() => updates++);
  return () => updates;
}

Finder get pages => find.byType(PageView);

double page(WidgetTester tester) =>
    tester.widget<PageView>(pages).controller!.page!;

double gridHeight(WidgetTester tester) => tester.getSize(pages).height;

/// Drags slowly across [fraction] of the calendar's width and lets go
/// without flinging, so where it settles depends only on how far it went.
Future<void> slowDrag(WidgetTester tester, double fraction) async {
  final width = tester.getSize(pages).width;
  await tester.timedDrag(
    pages,
    Offset(-width * fraction, 0),
    const Duration(seconds: 2),
  );
  await tester.pumpAndSettle();
}

void main() {
  late MarkdayController controller;

  setUp(() => controller = MarkdayController(initialMonth: DateTime(2026, 12)));
  tearDown(() => controller.dispose());

  testWidgets('swiping moves between months with one update each',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));
    final updates = countUpdates(controller);

    await tester.fling(pages, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2027, 1));
    expect(find.text('January 2027'), findsOneWidget);
    expect(updates(), 1);

    await tester.fling(pages, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2026, 12));
    expect(find.text('December 2026'), findsOneWidget);
    expect(updates(), 2);
  });

  testWidgets('a mouse can drag between months', (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));

    await tester.fling(
      pages,
      const Offset(-300, 0),
      1000,
      deviceKind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2027, 1));
  });

  testWidgets('the month follows the finger and settles when let go halfway',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));
    final updates = countUpdates(controller);
    final width = tester.getSize(pages).width;

    final gesture = await tester.startGesture(tester.getCenter(pages));
    // The first move only gets past the drag slop.
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(Offset(-width * 0.3, 0));
    await tester.pump();
    expect(page(tester), isNot(page(tester).roundToDouble()));
    // Nothing changes until the swipe settles.
    expect(find.text('December 2026'), findsOneWidget);
    expect(updates(), 0);
    await gesture.up();
    await tester.pumpAndSettle();

    // Less than half way: back to December, with no update.
    expect(controller.month, DateTime(2026, 12));
    expect(updates(), 0);

    // More than half way: on to January, with one update.
    await slowDrag(tester, 0.6);
    expect(controller.month, DateTime(2027, 1));
    expect(find.text('January 2027'), findsOneWidget);
    expect(page(tester), page(tester).roundToDouble());
    expect(updates(), 1);
  });

  testWidgets('the height follows the swipe from a 5-week to a 6-week month',
      (tester) async {
    // July 2026 has 5 weeks in the grid, August 2026 has 6.
    controller.showMonth(DateTime(2026, 7));
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));
    final short = gridHeight(tester);

    final width = tester.getSize(pages).width;
    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(Offset(-width / 2, 0));
    await tester.pump();
    final halfway = gridHeight(tester);
    await gesture.moveBy(Offset(-width / 4, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    final tall = gridHeight(tester);

    expect(controller.month, DateTime(2026, 8));
    expect(tall, greaterThan(short));
    expect(halfway, greaterThan(short));
    expect(halfway, lessThan(tall));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the height uses the first day of the week', (tester) async {
    // August 2027 starts on a Sunday: 6 rows from Monday, 5 from Sunday.
    controller.showMonth(DateTime(2027, 8));
    for (final (firstDay, rows) in [
      (DateTime.monday, 6),
      (DateTime.sunday, 5),
    ]) {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        key: ValueKey(firstDay),
        controller: controller,
        firstDayOfWeek: firstDay,
      )));
      expect(gridHeight(tester), rows * 52);
    }
  });

  testWidgets('the height includes the rows made taller by event bars',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      events: [
        MarkdayEvent(
          title: 'Hiring drive',
          date: DateTime(2026, 12, 8),
          end: DateTime(2026, 12, 10),
        ),
      ],
    )));
    // December 2026 has 5 weeks, and the bar makes one of them taller.
    final withBar = gridHeight(tester);
    expect(withBar, greaterThan(5 * 52));

    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(Offset(-tester.getSize(pages).width / 2, 0));
    await tester.pump();
    expect(gridHeight(tester), lessThan(withBar));
    await gesture.moveBy(Offset(-tester.getSize(pages).width / 4, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    // January 2027 has 5 weeks and no bars.
    expect(controller.month, DateTime(2027, 1));
    expect(gridHeight(tester), 5 * 52);
  });

  testWidgets('dimPastDays reaches the months that are swiped to',
      (tester) async {
    // Every day of 2020 is in the past.
    controller.showMonth(DateTime(2020, 1));
    for (final dim in [true, false]) {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        key: ValueKey(dim),
        controller: controller,
        dimPastDays: dim,
      )));
      await tester.fling(pages, const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();

      expect(controller.month, DateTime(2020, 2));
      final cell = tester.widget<DayCell>(
        find.ancestor(of: find.text('15'), matching: find.byType(DayCell)),
      );
      expect(cell.isPast, dim);
      controller.showMonth(DateTime(2020, 1));
    }
  });

  testWidgets('the arrows and the controller slide the months too',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));
    final updates = countUpdates(controller);
    final start = page(tester);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(page(tester), greaterThan(start));
    expect(page(tester), lessThan(start + 1));
    await tester.pumpAndSettle();
    expect(page(tester), start + 1);
    expect(updates(), 1);

    controller.previousMonth();
    await tester.pumpAndSettle();
    expect(page(tester), start);
    expect(find.text('December 2026'), findsOneWidget);
    expect(updates(), 2);
  });

  testWidgets('a far month does not slide through the months between',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));
    final updates = countUpdates(controller);
    final start = page(tester);

    controller.showMonth(DateTime(2030, 6));
    final target = start + 42;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(page(tester), greaterThanOrEqualTo(target - 1));
    }
    await tester.pumpAndSettle();
    expect(page(tester), target);
    expect(find.text('June 2030'), findsOneWidget);
    expect(updates(), 1);
  });

  testWidgets('right to left, swiping towards the right goes forward',
      (tester) async {
    await tester.pumpWidget(wrap(
      MarkdayCalendar(controller: controller),
      textDirection: TextDirection.rtl,
    ));

    await tester.fling(pages, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2027, 1));
  });

  testWidgets('with reduce motion, months change without sliding',
      (tester) async {
    await tester.pumpWidget(wrap(
      MarkdayCalendar(controller: controller),
      disableAnimations: true,
    ));
    final start = page(tester);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(page(tester), start + 1);

    controller.showMonth(DateTime(2027, 6));
    await tester.pump();
    expect(page(tester), start + 6);

    // A swipe snaps onto the month as soon as it is let go.
    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(Offset(-tester.getSize(pages).width * 0.6, 0));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(page(tester), start + 7);
    expect(controller.month, DateTime(2027, 7));
  });

  testWidgets('swiping stops at firstMonth and lastMonth', (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      firstMonth: DateTime(2026, 12),
      lastMonth: DateTime(2027, 1),
    )));

    await tester.fling(pages, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2026, 12));

    for (var i = 0; i < 2; i++) {
      await tester.fling(pages, const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
    }
    expect(controller.month, DateTime(2027, 1));
    expect(find.text('January 2027'), findsOneWidget);
  });

  testWidgets('the page still scrolls up and down over the calendar',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(wrap(ListView(
      controller: scroll,
      children: [
        MarkdayCalendar(controller: controller),
        const SizedBox(height: 1000),
      ],
    )));

    await tester.drag(pages, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(controller.month, DateTime(2026, 12));
  });

  testWidgets('tapping a day works after a swipe', (tester) async {
    DateTime? tapped;
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      onDaySelected: (day, _) => tapped = day,
    )));

    await tester.fling(pages, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pump();
    expect(tapped, DateTime(2027, 1, 15));
    expect(controller.selectedDay, DateTime(2027, 1, 15));
  });
}
