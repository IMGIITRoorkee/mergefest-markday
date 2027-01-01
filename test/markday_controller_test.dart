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

  test('selectVisibleDay keeps the month and respects its limits', () {
    final december = DateTime(2026, 12);
    final january = DateTime(2027, 1);
    final controller = MarkdayController(initialMonth: december);
    addTearDown(controller.dispose);
    controller.setMonthLimits(december, january);
    controller.selectRange(december, january);
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.selectVisibleDay(january);
    expect(controller.month, december);
    expect(controller.selectedDay, january);
    expect(controller.rangeStart, isNull);
    expect(controller.rangeEnd, isNull);

    controller.selectVisibleDay(january);
    controller.selectVisibleDay(DateTime(2027, 2));
    expect(controller.selectedDay, january);
    expect(notifications, 1);
  });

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

  testWidgets(
    'disabling the selected day clears selection without setState during build',
    (tester) async {
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      await tester
          .pumpWidget(wrap(_DisableSundaysHost(controller: controller)));

      // Dec 6, 2026 is a Sunday.
      await tester.tap(find.text('6'));
      await tester.pump();
      expect(controller.selectedDay, DateTime(2026, 12, 6));
      expect(find.text('Selected: 6'), findsOneWidget);

      // Turning on Disable Sundays must clear selection after build without throwing.
      await tester.tap(find.text('Disable Sundays'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.selectedDay, isNull);
      expect(find.text('No day selected'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets(
    'controller.selectDay on a disabled day clears selection even without parent rebuild',
    (tester) async {
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));

      await tester.pumpWidget(
        wrap(
          MarkdayCalendar(
            controller: controller,
            isDayEnabled: (day) => day.weekday != DateTime.sunday,
          ),
        ),
      );

      // Dec 6, 2026 is a Sunday (disabled); parent widget never rebuilds.
      controller.selectDay(DateTime(2026, 12, 6));
      await tester.pumpAndSettle();

      expect(controller.selectedDay, isNull);
      controller.dispose();
    },
  );
}

class _DisableSundaysHost extends StatefulWidget {
  const _DisableSundaysHost({required this.controller});

  final MarkdayController controller;

  @override
  State<_DisableSundaysHost> createState() => _DisableSundaysHostState();
}

class _DisableSundaysHostState extends State<_DisableSundaysHost> {
  bool _disableSundays = false;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    setState(() => _selectedDay = widget.controller.selectedDay);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MarkdayCalendar(
          controller: widget.controller,
          isDayEnabled: (day) =>
              !_disableSundays || day.weekday != DateTime.sunday,
        ),
        TextButton(
          onPressed: () => setState(() => _disableSundays = true),
          child: const Text('Disable Sundays'),
        ),
        Text(
          _selectedDay == null
              ? 'No day selected'
              : 'Selected: ${_selectedDay!.day}',
        ),
      ],
    );
  }
}
