import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

Finder get pages => find.byType(PageView);

void main() {
  late MarkdayController controller;
  late List<DateTime> changes;

  setUp(() {
    controller = MarkdayController(initialMonth: DateTime(2026, 12));
    changes = [];
  });
  tearDown(() => controller.dispose());

  Widget calendar({MarkdayController? using}) => MarkdayCalendar(
        controller: using ?? controller,
        onMonthChanged: changes.add,
      );

  testWidgets('is not called when the calendar first appears', (tester) async {
    await tester.pumpWidget(wrap(calendar()));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('is called once for each month change, with its first day',
      (tester) async {
    await tester.pumpWidget(wrap(calendar()));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 1)]);

    await tester.fling(pages, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 1), DateTime(2026, 12)]);

    controller.showMonth(DateTime(2027, 5, 20));
    await tester.pumpAndSettle();
    expect(changes.last, DateTime(2027, 5));

    // Selecting a day in another month moves to it.
    controller.selectDay(DateTime(2027, 3, 9));
    await tester.pumpAndSettle();
    expect(changes.last, DateTime(2027, 3));
    expect(changes, hasLength(4));
  });

  testWidgets('is not called when something else changes', (tester) async {
    await tester.pumpWidget(wrap(calendar()));

    controller.selectDay(DateTime(2026, 12, 20));
    controller.showMonth(DateTime(2026, 12, 31));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('the keyboard moves months too', (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      autofocus: true,
      onMonthChanged: changes.add,
    )));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 1)]);
  });

  testWidgets('works without a controller of its own', (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2026, 12),
      onMonthChanged: changes.add,
    )));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2026, 11)]);
  });

  testWidgets('a new controller on another month counts as a change',
      (tester) async {
    final other = MarkdayController(initialMonth: DateTime(2027, 8));
    addTearDown(other.dispose);
    await tester.pumpWidget(wrap(calendar()));

    await tester.pumpWidget(wrap(calendar(using: other)));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 8)]);
  });

  testWidgets('in week format it follows the first day of the visible week',
      (tester) async {
    // A selected day keeps the week from depending on today's date.
    final weekly = MarkdayController(
      initialMonth: DateTime(2026, 12),
      initialSelectedDay: DateTime(2026, 12, 29),
    );
    addTearDown(weekly.dispose);
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: weekly,
      format: MarkdayFormat.week,
      firstDayOfWeek: DateTime.monday,
      onMonthChanged: changes.add,
    )));
    await tester.pumpAndSettle();
    expect(weekly.weekStart, DateTime(2026, 12, 28));
    expect(changes, isEmpty);

    // Still the week of Dec 28 - Jan 3, so the row hasn't moved.
    weekly.selectDay(DateTime(2027, 1, 2));
    await tester.pumpAndSettle();
    expect(weekly.weekStart, DateTime(2026, 12, 28));
    expect(changes, isEmpty);

    weekly.nextWeek();
    await tester.pumpAndSettle();
    expect(weekly.weekStart, DateTime(2027, 1, 4));
    expect(changes, [DateTime(2027, 1)]);

    // Another week in January isn't a change.
    weekly.nextWeek();
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 1)]);
  });

  testWidgets('narrowing the months so the month is clamped counts as a change',
      (tester) async {
    controller.showMonth(DateTime(2027, 3));
    await tester.pumpWidget(wrap(calendar()));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);

    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      lastMonth: DateTime(2027, 2),
      onMonthChanged: changes.add,
    )));
    await tester.pumpAndSettle();
    expect(controller.month, DateTime(2027, 2));
    expect(changes, [DateTime(2027, 2)]);
  });

  testWidgets('a month changed while the calendar was gone is not reported',
      (tester) async {
    await tester.pumpWidget(wrap(calendar()));
    await tester.pumpWidget(wrap(const SizedBox()));

    controller.showMonth(DateTime(2027, 6));
    await tester.pumpWidget(wrap(calendar()));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('switching format is not reported', (tester) async {
    final toggled = MarkdayController(
      initialMonth: DateTime(2027, 1),
      initialSelectedDay: DateTime(2027, 1, 1),
    );
    addTearDown(toggled.dispose);
    Widget withFormat(MarkdayFormat format) => wrap(MarkdayCalendar(
          controller: toggled,
          format: format,
          firstDayOfWeek: DateTime.monday,
          onMonthChanged: changes.add,
        ));

    await tester.pumpWidget(withFormat(MarkdayFormat.month));
    await tester.pumpAndSettle();
    // The week of Jan 1 starts on Dec 28, but that's not a change.
    await tester.pumpWidget(withFormat(MarkdayFormat.week));
    await tester.pumpAndSettle();
    expect(toggled.weekStart, DateTime(2026, 12, 28));
    await tester.pumpWidget(withFormat(MarkdayFormat.month));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);

    // A real change afterwards is still reported.
    toggled.nextMonth();
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 2)]);
  });
}
