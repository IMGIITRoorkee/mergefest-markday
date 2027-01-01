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
    await tester
        .pumpWidget(wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))));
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
    await tester
        .pumpWidget(wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))));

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

  group('the timeline', () {
    final events = [
      MarkdayEvent(title: 'Acme OA', date: DateTime(2026, 12, 16, 10)),
    ];

    /// The day numbers drawn in bold, which is only today's.
    List<String?> boldDays(WidgetTester tester) => [
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            if (int.tryParse(text.data ?? '') != null &&
                text.style?.fontWeight == FontWeight.w800)
              text.data,
        ];

    testWidgets('moves its today line at midnight, and nothing else',
        (tester) async {
      await tester.pumpWidget(wrap(MarkdayTimeline(events: events)));
      await tester.pump();
      expect(boldDays(tester), ['15']);
      final before = tester.getTopLeft(find.text('15'));

      await wait(tester, const Duration(seconds: 60));
      expect(boldDays(tester), ['15']);
      await wait(tester, const Duration(seconds: 30));
      expect(boldDays(tester), ['16']);
      expect(tester.getTopLeft(find.text('15')), before);
    });

    testWidgets('stays on the today it was given', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayTimeline(today: DateTime(2026, 12, 15), events: events)),
      );
      await tester.pump();
      await wait(tester, const Duration(seconds: 90));
      expect(boldDays(tester), ['15']);
    });
  });
}
