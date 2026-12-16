import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test(
    'controller updates month and selectedDay and notifies once per change',
    () {
      final controller = MarkdayController(
        initialMonth: DateTime(2026, 12, 15),
      );
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.month, DateTime(2026, 12));
      expect(controller.selectedDay, isNull);

      controller.selectDay(DateTime(2027, 2, 10, 14, 30));
      expect(controller.selectedDay, DateTime(2027, 2, 10));
      expect(controller.month, DateTime(2027, 2));
      expect(notifications, 1);

      controller.selectDay(DateTime(2027, 2, 10));
      expect(notifications, 1);

      controller.nextMonth();
      expect(controller.month, DateTime(2027, 3));
      expect(notifications, 2);

      controller.previousMonth();
      expect(controller.month, DateTime(2027, 2));
      expect(notifications, 3);

      controller.clearSelection();
      expect(controller.selectedDay, isNull);
      expect(controller.month, DateTime(2027, 2));
      expect(notifications, 4);

      controller.dispose();
    },
  );

  testWidgets('taps and controller stay in sync without feedback loops', (
    tester,
  ) async {
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    var controllerUpdates = 0;
    var tapCallbacks = 0;

    controller.addListener(() => controllerUpdates++);

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          controller: controller,
          onDaySelected: (day, _) {
            tapCallbacks++;
            controller.selectDay(day);
          },
        ),
      ),
    );

    await tester.tap(find.text('10'));
    await tester.pump();

    expect(controller.selectedDay, DateTime(2026, 12, 10));
    expect(controllerUpdates, 1);
    expect(tapCallbacks, 1);

    controller.selectDay(DateTime(2027, 1, 18));
    await tester.pump();

    expect(find.text('January 2027'), findsOneWidget);
    expect(controller.selectedDay, DateTime(2027, 1, 18));
    expect(controllerUpdates, 2);
    expect(tapCallbacks, 1);

    controller.dispose();
  });

  testWidgets(
    'swapping or removing controller detaches old listeners cleanly',
    (tester) async {
      final first = MarkdayController(initialMonth: DateTime(2026, 12));
      final second = MarkdayController(initialMonth: DateTime(2027, 3));

      await tester.pumpWidget(wrap(MarkdayCalendar(controller: first)));
      expect(find.text('December 2026'), findsOneWidget);

      await tester.pumpWidget(wrap(MarkdayCalendar(controller: second)));
      await tester.pump();
      expect(find.text('March 2027'), findsOneWidget);

      first.showMonth(DateTime(2026, 5));
      await tester.pump();
      expect(find.text('March 2027'), findsOneWidget);
      first.dispose();

      await tester.pumpWidget(wrap(const MarkdayCalendar()));
      await tester.pump();
      second.dispose();

      // Disposing an active external controller while mounted must not crash on unmount.
      final active = MarkdayController(initialMonth: DateTime(2026, 12));
      await tester.pumpWidget(wrap(MarkdayCalendar(controller: active)));
      active.dispose();
      await tester.pumpWidget(wrap(const SizedBox.shrink()));
    },
  );
}
