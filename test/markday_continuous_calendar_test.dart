import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
import 'package:markday/src/widgets/month_header.dart';
import 'package:markday/src/widgets/month_grid.dart';

void main() {
  final december = DateTime(2026, 12);
  final january = DateTime(2027, 1);
  final selected = DateTime(2026, 12, 22);

  Finder cell(DateTime date) => find
      .byWidgetPredicate((widget) => widget is DayCell && widget.day == date);

  double offsetInList(WidgetTester tester, Finder day) =>
      tester.getTopLeft(day).dy - tester.getTopLeft(find.byType(ListView)).dy;

  Widget calendar(MarkdayController controller,
      {DateTime? first, double width = 390}) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: width,
          child: MarkdayContinuousCalendar(
            controller: controller,
            firstMonth: first ?? DateTime(2026, 10),
            lastMonth: DateTime(2027, 3),
          ),
        ),
      ),
    );
  }

  testWidgets('New Year shares one row and scrolling keeps the selection',
      (tester) async {
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller));
    final labels = tester.getTopLeft(find.byType(WeekdayLabels));
    final eve = cell(DateTime(2026, 12, 31));
    final first = cell(january);
    expect(tester.getCenter(eve).dy, tester.getCenter(first).dy);
    expect(tester.getCenter(eve).dx, lessThan(tester.getCenter(first).dx));
    expect(find.text('January 2027'), findsOneWidget);
    expect(cell(DateTime(2027, 3, 15)), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -340));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(WeekdayLabels)), labels);
    expect(tester.widget<MonthHeader>(find.byType(MonthHeader)).month, january);
    expect(controller.month, january);
    expect(controller.selectedDay, selected);

    await tester.drag(find.byType(ListView), const Offset(0, 170));
    await tester.pumpAndSettle();
    expect(controller.month, december);
    expect(controller.selectedDay, selected);
  });

  testWidgets('showMonth goes to the week containing the 1st once',
      (tester) async {
    final controller = MarkdayController(initialSelectedDay: selected);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller));
    final top = offsetInList(tester, cell(december));
    final months = <DateTime>[];
    controller.addListener(() => months.add(controller.month));

    controller.showMonth(january);
    await tester.pumpAndSettle();
    expect(offsetInList(tester, cell(january)), top);
    expect(controller.selectedDay, selected);
    expect(months, [january]);

    controller.showMonth(DateTime(2027, 4));
    await tester.pumpAndSettle();
    expect(offsetInList(tester, cell(DateTime(2027, 3))), top);
    expect(months, [january, DateTime(2027, 3)]);
  });

  testWidgets('adding earlier weeks and resizing keep the top week',
      (tester) async {
    final controller = MarkdayController(initialMonth: december);
    addTearDown(controller.dispose);
    await tester.pumpWidget(calendar(controller, first: december));
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    final date = cell(DateTime(2026, 12, 17));
    final offset = offsetInList(tester, date);
    await tester.pumpWidget(calendar(controller, width: 320));
    await tester.pumpAndSettle();
    expect(offsetInList(tester, date), offset);
    await tester.tap(date);
    await tester.pumpAndSettle();
    expect(controller.selectedDay, DateTime(2026, 12, 17));
  });

  testWidgets('tapping a later month in RTL keeps the list still',
      (tester) async {
    final controller = MarkdayController(initialMonth: december);
    addTearDown(controller.dispose);
    final event = MarkdayEvent(
      title: 'Interview',
      date: DateTime(2026, 12, 25),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    final picked = <MarkdayEvent>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: MarkdayContinuousCalendar(
            controller: controller,
            firstMonth: december,
            lastMonth: january,
            events: [event],
            firstDayOfWeek: DateTime.sunday,
            isDayEnabled: (day) => day.day != 31,
            onDaySelected: (_, events) => picked.addAll(events),
          ),
        ),
      ),
    ));
    expect(cell(DateTime(2026, 11, 30)), findsNothing);
    final eve = cell(DateTime(2026, 12, 31));
    final first = cell(january);
    final position = tester.getCenter(first);
    expect(tester.getCenter(eve).dx, greaterThan(position.dx));
    await tester.tap(eve);
    expect(controller.selectedDay, isNull);
    controller.selectDay(DateTime(2026, 12, 31));
    await tester.pumpAndSettle();
    expect(controller.selectedDay, isNull);
    expect(tester.widget<DayCell>(first).events, [event]);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(controller.month, december);
    expect(controller.selectedDay, january);
    expect(tester.getCenter(first), position);
    expect(picked, [event]);
    await tester.pumpWidget(const SizedBox());
    expect(controller.canShowMonth(DateTime(2027, 2)), isTrue);
  });
}
