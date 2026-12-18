import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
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

    await tester.pumpWidget(
      wrap(
        Column(
          children: [
            Focus(focusNode: beforeFocus, child: const SizedBox(height: 10)),
            MarkdayCalendar(initialMonth: DateTime(2026, 12)),
            Focus(focusNode: afterFocus, child: const SizedBox(height: 10)),
          ],
        ),
      ),
    );

    beforeFocus.requestFocus();
    await tester.pump();
    expect(beforeFocus.hasFocus, isTrue);

    // Tab 1: Previous month button, Tab 2: Next month button, Tab 3: Calendar grid
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(beforeFocus.hasFocus, isFalse);
    expect(afterFocus.hasFocus, isFalse);

    // Tab 4: Immediately exits the entire calendar grid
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

    // Without a selection, Tab into the current month focuses today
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

    // Tab into grid (Dec 1, 2025)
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

    // Non-leap year: Jan 31, 2027 -> PageDown clamps to Feb 28, 2027
    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(2027, 1),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );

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
    final now = DateTime.now();
    expect(selected, DateTime(now.year, now.month, now.day));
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

    // Tab into grid (Nov 1, 2026)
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
      'keeps focus on the visible ring day at firstMonth, lastMonth, and Home edges',
      (tester) async {
    // Use June 2025 so DateTime.now() is outside firstMonth..lastMonth for Home.
    final controller = MarkdayController(initialMonth: DateTime(2025, 6));
    DateTime? selected;

    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          controller: controller,
          firstMonth: DateTime(2025, 6),
          lastMonth: DateTime(2025, 6),
          onDaySelected: (day, _) => selected = day,
        ),
      ),
    );

    // Select Jun 18, then move ring to Jun 17 -> Jun 10 -> Jun 3
    await tester.tap(find.text('18'));
    await tester.pump();
    expect(selected, DateTime(2025, 6, 18));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();

    // Blocked moves past firstMonth and Home keep focus on Jun 3 (not Jun 18)
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 6, 3));

    // Subsequent navigation starts from Jun 3, not Jun 18
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 6, 10));

    // Without a selected day, repeated Down/PageDown at lastMonth stays on Jun 30
    controller.clearSelection();
    selected = null;
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // Jun 17
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // Jun 24
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 25
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 26
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 27
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 28
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 29
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // Jun 30
    await tester
        .sendKeyEvent(LogicalKeyboardKey.arrowDown); // blocked at lastMonth
    await tester
        .sendKeyEvent(LogicalKeyboardKey.pageDown); // blocked at lastMonth
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // still Jun 30
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, DateTime(2025, 6, 30));
  });

  testWidgets(
    'arrow keys and focus ring work with Sunday-start weeks and multi-day event bars',
    (tester) async {
      DateTime? selected;
      List<MarkdayEvent> selectedEvents = const [];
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

      // Default initial focus is Jun 1; move down one week to Jun 8 (Sunday),
      // then right three days to Jun 11 (covered by the multi-day bar).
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
}
