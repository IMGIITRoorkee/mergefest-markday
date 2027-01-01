import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/day_change.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      builder: (context, home) =>
          Directionality(textDirection: direction, child: home!),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('Tab enters grid once and exits past all day cells on next Tab', (
    tester,
  ) async {
    final beforeFocus = FocusNode();
    final afterFocus = FocusNode();

    final now = DateTime.now();

    await tester.pumpWidget(
      wrap(
        Column(
          children: [
            Focus(focusNode: beforeFocus, child: const SizedBox(height: 10)),
            MarkdayCalendar(initialMonth: DateTime(now.year, now.month)),
            Focus(focusNode: afterFocus, child: const SizedBox(height: 10)),
          ],
        ),
      ),
    );

    beforeFocus.requestFocus();
    await tester.pump();
    expect(beforeFocus.hasFocus, isTrue);

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Next month
    // Tab 4: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    expect(beforeFocus.hasFocus, isFalse);
    expect(afterFocus.hasFocus, isFalse);

    // Tab 5: Immediately exits the entire calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(afterFocus.hasFocus, isTrue);

    beforeFocus.dispose();
    afterFocus.dispose();
  });

  testWidgets(
      'initial focus prefers selectedDay, then today, then 1st of month', (
    tester,
  ) async {
    DateTime? selected;
    final now = DateTime.now();

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(now.year, now.month),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Next month
    // Tab 4: Calendar grid (Today is disabled)
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(now.year, now.month, now.day));

    // When a day is already selected in the month, re-entering focuses that day
    final pickedDay = now.day == 15 ? 16 : 15;
    await tester.tap(find.text('$pickedDay').first);
    await tester.pump();
    expect(selected, DateTime(now.year, now.month, pickedDay));

    // Tab out and back in -> focused day matches selectedDay
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, DateTime(now.year, now.month, pickedDay));
  });

  testWidgets('arrows cross month and year boundaries without selecting days', (
    tester,
  ) async {
    DateTime? selected;

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(2025, 12),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Today
    // Tab 4: Next month
    // Tab 5: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    // Move to Dec 31, 2025 (30 days right) -> still December 2025, nothing selected
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.pump();
    expect(find.text('December 2025'), findsOneWidget);
    expect(selected, isNull);

    // One more ArrowRight crosses year edge into Jan 1, 2026
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('January 2026'), findsOneWidget);
    expect(selected, isNull);

    // ArrowLeft crosses year edge back to Dec 31, 2025
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('December 2025'), findsOneWidget);

    // ArrowUp moves -7 days to Dec 24, ArrowDown moves +7 days back to Dec 31
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 12, 31));
  });

  testWidgets(
      'PageUp, PageDown clamp end-of-month across non-leap and leap years, and Home jumps to today',
      (
    tester,
  ) async {
    DateTime? selected;
    final fixedToday = DateTime(2026, 12, 15);
    currentTime = () => fixedToday;
    addTearDown(() => currentTime = DateTime.now);

    // Non-leap year: Jan 31, 2027 -> PageDown clamps to Feb 28, 2027
    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(2027, 1),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Today
    // Tab 4: Next month
    // Tab 5: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.text('February 2027'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, DateTime(2027, 2, 28));

    // PageUp goes back to January 2027
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);

    // Leap year: Jan 31, 2028 -> PageDown clamps to Feb 29, 2028
    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          key: const ValueKey('leap'),
          initialMonth: DateTime(2028, 1),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );
    await tester.pump();

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Today
    // Tab 4: Next month
    // Tab 5: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.text('February 2028'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2028, 2, 29));

    // Home jumps back to today
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, fixedToday);
  });

  testWidgets(
      'RTL reverses Left/Right arrows and disabled days allow focus traversal without selection',
      (
    tester,
  ) async {
    DateTime? selected;

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(2026, 11),
          isDayEnabled: (day) => day.day != 2,
          onDaySelected: (day, _) => selected = day,
        ),
        direction: TextDirection.rtl,
      ),
    );

    // Tab 1: Previous month
    // Tab 2: Month/year picker
    // Tab 3: Today
    // Tab 4: Next month
    // Tab 5: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    // In RTL, ArrowLeft advances +1 day to Nov 2 (disabled)
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, isNull);

    // ArrowLeft again moves past disabled Nov 2 onto enabled Nov 3
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2026, 11, 3));

    // In RTL, ArrowRight goes -1 day back to disabled Nov 2, then Nov 1
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2026, 11, 1));
  });

  testWidgets(
      'respects firstMonth/lastMonth limits, syncs focus with controller, and preserves focus after tap',
      (
    tester,
  ) async {
    DateTime? selected;
    final controller = MarkdayController(
      initialMonth: DateTime(2025, 6),
      initialSelectedDay: DateTime(2025, 6, 18),
    );

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          controller: controller,
          autofocus: true,
          firstMonth: DateTime(2025, 6),
          lastMonth: DateTime(2025, 6),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );
    await tester.pump();

    // All three header buttons are disabled at single-month limit, so grid keeps autofocus
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft); // blocked at Jun 1
    await tester
        .sendKeyEvent(LogicalKeyboardKey.pageUp); // blocked at firstMonth
    await tester
        .sendKeyEvent(LogicalKeyboardKey.pageDown); // blocked at lastMonth
    await tester
        .sendKeyEvent(LogicalKeyboardKey.home); // blocked outside limits
    await tester.pump();
    expect(controller.month, DateTime(2025, 6));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 6, 17));
// Tapping a day updates focusedDay to that day while hiding focus ring until next key
    await tester.tap(find.text('10'));
    await tester.pump();
    expect(selected, DateTime(2025, 6, 10));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // Jun 3
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 6, 3));
  });
  testWidgets(
    'arrow keys and focus ring work with Sunday-start weeks and multi-day event bars',
    (tester) async {
      DateTime? selected;
      List selectedEvents = const [];
      final controller = MarkdayController(initialMonth: DateTime(2025, 6));
      final multiDay = MarkdayEvent(
        title: 'Hiring drive',
        date: DateTime(2025, 6, 10, 9),
        end: DateTime(2025, 6, 12, 18),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayCalendar(
              controller: controller,
              autofocus: true,
              firstDayOfWeek: DateTime.sunday,
              events: [multiDay],
              onDaySelected: (day, events) {
                selected = day;
                selectedEvents = events;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // Jun 8
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 9
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 10
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 11
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, DateTime(2025, 6, 11));
      expect(selectedEvents, [multiDay]);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Enter and Space work like a tap in MarkdaySelectionMode.range including reverse order, disabled days, and third-tap reset',
    (tester) async {
      DateTime? reportedStart;
      DateTime? reportedEnd;
      var tapCallbackCount = 0;
      final controller = MarkdayController(initialMonth: DateTime(2025, 6));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayCalendar(
              controller: controller,
              autofocus: true,
              selectionMode: MarkdaySelectionMode.range,
              isDayEnabled: (day) => day.day != 2,
              onDaySelected: (_, __) => tapCallbackCount++,
              onRangeSelected: (start, end) {
                reportedStart = start;
                reportedEnd = end;
              },
            ),
          ),
        ),
      );
      await tester.pump();
// Move to disabled Jun 2: Enter/Space are ignored just like a tap
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 2
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.rangeStart, isNull);
      expect(controller.rangeEnd, isNull);
// Move to Jun 5 and press Enter -> sets rangeStart = Jun 5, rangeEnd = null
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 3
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 4
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 5
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.rangeStart, DateTime(2025, 6, 5));
      expect(controller.rangeEnd, isNull);
      expect(reportedStart, DateTime(2025, 6, 5));
      expect(reportedEnd, isNull);
// Move earlier to Jun 3 and press Space -> swaps to [Jun 3, Jun 5]
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft); // Jun 4
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft); // Jun 3
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.rangeStart, DateTime(2025, 6, 3));
      expect(controller.rangeEnd, DateTime(2025, 6, 5));
      expect(reportedStart, DateTime(2025, 6, 3));
      expect(reportedEnd, DateTime(2025, 6, 5));
// Third press (Enter on Jun 4) starts a new range
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 4
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.rangeStart, DateTime(2025, 6, 4));
      expect(controller.rangeEnd, isNull);
      expect(tapCallbackCount, 0);
    },
  );
  testWidgets('Home behaves the same as the Today button', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final controller = MarkdayController(
      initialMonth: DateTime(now.year, now.month + 3),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayCalendar(controller: controller, autofocus: true),
        ),
      ),
    );
    await tester.pump();
    final todayButton = find.byKey(const Key('today_button'));
    bool buttonEnabled() =>
        tester.widget<IconButton>(todayButton).onPressed != null;
    expect(buttonEnabled(), isTrue);
    expect(controller.month, DateTime(now.year, now.month + 3));
// Pressing Home jumps to today's month and disables the Today button
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(controller.month, DateTime(today.year, today.month));
    expect(buttonEnabled(), isFalse);
  });

  testWidgets(
      'autofocus defaults to false so MarkdayCalendar does not steal focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    );
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel,
        isNot('MarkdayCalendarGrid'));
  });
}
