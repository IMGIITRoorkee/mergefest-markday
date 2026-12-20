import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/day_change.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 12, 15, 23, 58, 30);
    currentTime = () => now;
  });
  tearDown(() => currentTime = DateTime.now);

  /// Lets [time] pass for the clock and the timers.
  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
    await tester.pump();
  }

  List<DateTime> ringedDays(WidgetTester tester) => [
        for (final cell in tester.widgetList<DayCell>(find.byType(DayCell)))
          if (cell.isToday) cell.day,
      ];

  testWidgets("moves today's ring at midnight", (tester) async {
    await tester.pumpWidget(wrap(const MarkdayCalendar()));
    expect(ringedDays(tester), [DateTime(2026, 12, 15)]);

    await wait(tester, const Duration(seconds: 60));
    await wait(tester, const Duration(seconds: 29));
    expect(ringedDays(tester), [DateTime(2026, 12, 15)]);

    await wait(tester, const Duration(seconds: 1));
    expect(ringedDays(tester), [DateTime(2026, 12, 16)]);

    // And again the night after.
    now = DateTime(2026, 12, 16, 23, 59, 59);
    await tester.pump(const Duration(minutes: 1));
    expect(ringedDays(tester), [DateTime(2026, 12, 16)]);
    await wait(tester, const Duration(seconds: 1));
    expect(ringedDays(tester), [DateTime(2026, 12, 17)]);
  });

  testWidgets('keeps the month and the selected day at midnight',
      (tester) async {
    now = DateTime(2026, 12, 31, 23, 59, 30);
    final controller =
        MarkdayController(initialSelectedDay: DateTime(2026, 12, 10));
    addTearDown(controller.dispose);
    await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));

    await wait(tester, const Duration(seconds: 30));
    expect(controller.month, DateTime(2026, 12));
    expect(controller.selectedDay, DateTime(2026, 12, 10));
    // 1 January is in December's last week.
    expect(ringedDays(tester), [DateTime(2027)]);
  });

  testWidgets('catches up within a minute after the device slept',
      (tester) async {
    await tester.pumpWidget(wrap(const MarkdayCalendar()));

    // The clock moved on by a night, but the timers didn't run.
    now = DateTime(2026, 12, 16, 8);
    await tester.pump(const Duration(minutes: 1));
    expect(ringedDays(tester), [DateTime(2026, 12, 16)]);
  });

  for (final linked in [false, true]) {
    testWidgets(
        'the agenda drops the day that ended'
        '${linked ? ', with a controller' : ''}', (tester) async {
      final controller = linked ? MarkdayController() : null;
      if (controller != null) addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrap(
          MarkdayAgenda(
            controller: controller,
            events: [
              MarkdayEvent(title: 'Acme OA', date: DateTime(2026, 12, 15, 18)),
              MarkdayEvent(title: 'Globex', date: DateTime(2026, 12, 16, 10)),
            ],
          ),
        ),
      );
      expect(find.text('Acme OA'), findsOneWidget);

      await wait(tester, const Duration(seconds: 60));
      expect(find.text('Acme OA'), findsOneWidget);
      await wait(tester, const Duration(seconds: 30));
      expect(find.text('Acme OA'), findsNothing);
      expect(find.text('Globex'), findsOneWidget);
    });
  }

  testWidgets('an agenda with a startDate stays on it', (tester) async {
    await tester.pumpWidget(
      wrap(
        MarkdayAgenda(
          startDate: DateTime(2026, 12, 15),
          events: [
            MarkdayEvent(title: 'Acme OA', date: DateTime(2026, 12, 15, 18)),
          ],
        ),
      ),
    );
    now = DateTime(2026, 12, 16);
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('Acme OA'), findsOneWidget);
  });
}
