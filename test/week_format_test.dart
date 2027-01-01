import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/week_bars.dart';

Widget calendar(MarkdayController controller, MarkdayFormat format,
    {int firstDayOfWeek = DateTime.monday}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 328,
        child: MarkdayCalendar(
          controller: controller,
          format: format,
          firstDayOfWeek: firstDayOfWeek,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a swipe moves one week across New Year and keeps selection',
      (tester) async {
    final selected = DateTime(2026, 12, 30);
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.month));
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    await tester.pumpAndSettle();
    final pages = find.byType(PageView);
    await tester.drag(pages, const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2027, 1, 4));
    expect(controller.weekFocus, DateTime(2027, 1, 6));
    expect(controller.selectedDay, selected);
    expect(find.byType(DayCell), findsNWidgets(7));

    await tester.drag(pages, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));
    expect(controller.weekFocus, selected);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.month));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(controller.selectedDay, selected);
  });

  testWidgets('week keyboard navigation keeps the focused cell in the row',
      (tester) async {
    final selected = DateTime(2026, 12, 27); // Sunday, last day of the row.
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MarkdayCalendar(
          controller: controller,
          format: MarkdayFormat.week,
          autofocus: true,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    Future<void> move(LogicalKeyboardKey key, DateTime expected) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      final cells = tester.widgetList<DayCell>(find.byType(DayCell));
      expect(cells, hasLength(7));
      expect(cells.singleWhere((cell) => cell.isFocused).day, expected);
      expect(controller.selectedDay, selected);
    }

    await move(LogicalKeyboardKey.arrowRight, DateTime(2026, 12, 28));
    await move(LogicalKeyboardKey.arrowDown, DateTime(2027, 1, 4));
    await move(LogicalKeyboardKey.arrowLeft, DateTime(2027, 1, 3));
    await move(LogicalKeyboardKey.arrowUp, DateTime(2026, 12, 27));
    await move(LogicalKeyboardKey.pageDown, DateTime(2027, 1, 27));
    await move(LogicalKeyboardKey.pageUp, selected);
    controller.showDay(DateTime(2026, 12, 31));
    await tester.pump();
    await move(LogicalKeyboardKey.arrowRight, DateTime(2027, 1, 1));
    await move(LogicalKeyboardKey.arrowLeft, DateTime(2026, 12, 31));
    await move(LogicalKeyboardKey.pageDown, DateTime(2027, 1, 31));
    await move(LogicalKeyboardKey.pageDown, DateTime(2027, 2, 28));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await move(LogicalKeyboardKey.home, today);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(controller.selectedDay, today);
  });

  testWidgets('Today returns to the current week within the same month',
      (tester) async {
    final now = DateTime.now();
    final selected = DateTime(now.year, now.month, now.day <= 14 ? 25 : 3);
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    final button = find.byKey(const Key('today_button'));
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(controller.weekStart,
        DateTime(now.year, now.month, now.day - now.weekday + 1));
    expect(controller.selectedDay, selected);
    expect(tester.widget<IconButton>(button).onPressed, isNull);
  });

  testWidgets('collapse uses the initial selection without a controller',
      (tester) async {
    final selected = DateTime(2026, 12, 30, 15);
    Widget build(MarkdayFormat format) => MaterialApp(
          home: Scaffold(
            body: MarkdayCalendar(
              initialSelectedDay: selected,
              format: format,
              onDaySelected: (_, __) => fail('Collapse must not select a day'),
            ),
          ),
        );
    await tester.pumpWidget(build(MarkdayFormat.month));
    await tester.pumpWidget(build(MarkdayFormat.week));
    await tester.pumpAndSettle();
    final cells = tester.widgetList<DayCell>(find.byType(DayCell));
    expect(cells, hasLength(7));
    expect(cells.first.day, DateTime(2026, 12, 28));
    expect(cells.singleWhere((cell) => cell.isSelected).day,
        DateTime(2026, 12, 30));
  });

  testWidgets('collapsing and expanding animate and keep the selected day',
      (tester) async {
    final selected = DateTime(2026, 12, 30);
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    double height() => tester.getSize(find.byType(MarkdayCalendar)).height;

    await tester.pumpWidget(calendar(controller, MarkdayFormat.month));
    final full = height();
    expect(controller.weekStart, isNull);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = height();
    await tester.pumpAndSettle();
    final collapsed = height();
    expect(halfway, inExclusiveRange(collapsed, full));
    expect(find.byType(DayCell), findsNWidgets(7));
    expect(controller.weekStart, DateTime(2026, 12, 28));
    expect(find.text('December 2026 – January 2027'), findsOneWidget);
    expect(controller.selectedDay, selected);

    await tester.pumpWidget(calendar(controller, MarkdayFormat.month));
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(), inExclusiveRange(collapsed, full));
    await tester.pumpAndSettle();
    expect(height(), full);
    expect(find.text('December 2026'), findsOneWidget);
    expect(controller.selectedDay, selected);
  });

  testWidgets('uses today in the current month without selecting it',
      (tester) async {
    final today = DateTime.now();
    final controller = MarkdayController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    expect(controller.weekStart,
        DateTime(today.year, today.month, today.day - today.weekday + 1));
    expect(controller.selectedDay, isNull);
  });

  testWidgets('uses the first of another month and follows firstDayOfWeek',
      (tester) async {
    final controller = MarkdayController(
      initialMonth: DateTime(2000, 2),
      initialSelectedDay: DateTime(2000, 1, 15),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week,
        firstDayOfWeek: DateTime.sunday));
    expect(controller.weekStart, DateTime(2000, 1, 30));
    expect(find.text('January 2000 – February 2000'), findsOneWidget);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    expect(controller.weekStart, DateTime(2000, 1, 31));
    expect(controller.selectedDay, DateTime(2000, 1, 15));
  });

  testWidgets('arrows move a week across New Year without changing selection',
      (tester) async {
    final selected = DateTime(2026, 12, 23);
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));
    expect(controller.month, DateTime(2026, 12));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2027, 1, 4));
    expect(find.text('January 2027'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));
    expect(controller.selectedDay, selected);

    await tester.tap(find.text('2'));
    await tester.pumpWidget(calendar(controller, MarkdayFormat.month));
    await tester.pumpAndSettle();
    expect(controller.selectedDay, DateTime(2027, 1, 2));
    expect(find.text('January 2027'), findsOneWidget);
  });

  testWidgets(
      'month commands still jump to months and selectDay reveals its week',
      (tester) async {
    final controller =
        MarkdayController(initialSelectedDay: DateTime(2026, 12, 16));
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, MarkdayFormat.week));
    controller.nextMonth();
    expect(controller.month, DateTime(2027, 1));
    expect(controller.weekStart, DateTime(2026, 12, 28));
    controller.previousMonth();
    expect(controller.month, DateTime(2026, 12));
    expect(controller.weekStart, DateTime(2026, 11, 30));
    controller.selectDay(DateTime(2026, 12, 16));
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
    controller.selectDay(DateTime(2028, 2, 29));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2028, 2, 28));
    expect(find.text('29'), findsOneWidget);
    expect(find.text('February 2028 – March 2028'), findsOneWidget);
  });

  testWidgets('partial weeks at both limits keep out-of-range days disabled',
      (tester) async {
    final controller =
        MarkdayController(initialSelectedDay: DateTime(2026, 12, 6));
    addTearDown(controller.dispose);
    final december = DateTime(2026, 12);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MarkdayCalendar(
          controller: controller,
          format: MarkdayFormat.week,
          firstMonth: december,
          lastMonth: december,
        ),
      ),
    ));
    expect(controller.canShowPreviousWeek, isFalse);
    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 11, 30));
    await tester.tap(find.text('30'));
    expect(controller.selectedDay, DateTime(2026, 12, 6));
    controller.selectDay(DateTime(2026, 12, 27));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));
    expect(controller.month, december);
    expect(controller.canShowNextWeek, isFalse);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(controller.weekStart, DateTime(2026, 12, 28));
    await tester.tap(find.text('1'));
    expect(controller.selectedDay, DateTime(2026, 12, 27));
  });

  testWidgets('a clamped week reports one update and mirrors in RTL',
      (tester) async {
    final controller = MarkdayController(initialMonth: DateTime(1999, 11));
    addTearDown(controller.dispose);
    var updates = 0;
    controller.addListener(() => updates++);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: MarkdayCalendar(
            controller: controller,
            format: MarkdayFormat.week,
            firstMonth: DateTime(2000, 1),
          ),
        ),
      ),
    ));
    expect(updates, 1);
    expect(controller.weekStart, DateTime(1999, 12, 27));
    expect(tester.getCenter(find.text('27')).dx,
        greaterThan(tester.getCenter(find.text('2')).dx));
    controller.previousWeek();
    expect(updates, 1);
    controller.nextWeek();
    expect(updates, 2);
    expect(controller.weekStart, DateTime(2000, 1, 3));
  });

  testWidgets(
      'a week without a controller keeps recurring dots and clipped bars',
      (tester) async {
    final drive = MarkdayEvent(
      title: 'Drive',
      date: DateTime(2026, 12, 26),
      end: DateTime(2026, 12, 31, 17),
    );
    final weekly = MarkdayEvent(
      title: 'Test',
      date: DateTime(2026, 12, 23),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    List<MarkdayEvent>? tapped;
    Widget build(MarkdayFormat format) => MaterialApp(
          home: Scaffold(
            body: MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              format: format,
              events: [drive, weekly],
              onDaySelected: (_, events) => tapped = events,
            ),
          ),
        );
    await tester.pumpWidget(build(MarkdayFormat.month));
    await tester.tap(find.text('29'));
    await tester.pumpWidget(build(MarkdayFormat.week));
    await tester.pumpAndSettle();
    expect(find.byType(EventBar), findsOneWidget);
    expect(find.byType(MarkerDot), findsOneWidget);
    await tester.tap(find.text('30'));
    expect(tapped, containsAll([drive, weekly]));
  });
}
