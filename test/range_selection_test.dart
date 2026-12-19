import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';

Widget wrap(Widget child, {ThemeData? theme}) =>
    MaterialApp(theme: theme, home: Scaffold(body: child));

Finder cellOf(DateTime day) => find.byWidgetPredicate(
      (w) => w is DayCell && w.day == day,
    );

DayCell cell(WidgetTester tester, DateTime day) =>
    tester.widget<DayCell>(cellOf(day));

Future<void> tapDay(WidgetTester tester, DateTime day) async {
  await tester.tap(cellOf(day));
  await tester.pump();
}

/// Every range reported to onRangeSelected, as (start, end).
typedef Report = (DateTime, DateTime?);

void main() {
  late List<Report> reports;
  late MarkdayController controller;

  setUp(() {
    reports = [];
    controller = MarkdayController(initialMonth: DateTime(2026, 12));
  });

  tearDown(() => controller.dispose());

  Widget rangeCalendar({
    bool Function(DateTime day)? isDayEnabled,
    void Function(DateTime, List<MarkdayEvent>)? onDaySelected,
    ThemeData? theme,
  }) =>
      wrap(
        MarkdayCalendar(
          controller: controller,
          selectionMode: MarkdaySelectionMode.range,
          isDayEnabled: isDayEnabled,
          onDaySelected: onDaySelected,
          onRangeSelected: (start, end) => reports.add((start, end)),
        ),
        theme: theme,
      );

  testWidgets('single day stays the default', (tester) async {
    DateTime? tapped;
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      onDaySelected: (day, _) => tapped = day,
      onRangeSelected: (start, end) => reports.add((start, end)),
    )));

    await tapDay(tester, DateTime(2026, 12, 10));
    await tapDay(tester, DateTime(2026, 12, 15));

    expect(tapped, DateTime(2026, 12, 15));
    expect(controller.selectedDay, DateTime(2026, 12, 15));
    expect(controller.rangeStart, isNull);
    expect(reports, isEmpty);
  });

  testWidgets('the first tap picks the start and reports a null end',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));

    expect(reports, [(DateTime(2026, 12, 15), null)]);
    expect(controller.rangeStart, DateTime(2026, 12, 15));
    expect(controller.rangeEnd, isNull);
    expect(cell(tester, DateTime(2026, 12, 15)).isSelected, isTrue);
    expect(cell(tester, DateTime(2026, 12, 16)).joinsPrevious, isFalse);
  });

  testWidgets('the second tap picks the end and fills the days between',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));

    expect(reports.last, (DateTime(2026, 12, 15), DateTime(2026, 12, 22)));

    final start = cell(tester, DateTime(2026, 12, 15));
    expect(start.isSelected, isTrue);
    expect((start.joinsPrevious, start.joinsNext), (false, true));

    final middle = cell(tester, DateTime(2026, 12, 18));
    expect(middle.isSelected, isFalse);
    expect((middle.joinsPrevious, middle.joinsNext), (true, true));

    final end = cell(tester, DateTime(2026, 12, 22));
    expect(end.isSelected, isTrue);
    expect((end.joinsPrevious, end.joinsNext), (true, false));

    final after = cell(tester, DateTime(2026, 12, 23));
    expect((after.joinsPrevious, after.joinsNext), (false, false));
  });

  testWidgets('a second tap before the start swaps them', (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 22));
    await tapDay(tester, DateTime(2026, 12, 15));

    expect(reports.last, (DateTime(2026, 12, 15), DateTime(2026, 12, 22)));
    expect(controller.rangeStart, DateTime(2026, 12, 15));
    expect(controller.rangeEnd, DateTime(2026, 12, 22));
  });

  testWidgets('a second tap on the start makes a one-day range',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 15));

    expect(reports.last, (DateTime(2026, 12, 15), DateTime(2026, 12, 15)));
    final day = cell(tester, DateTime(2026, 12, 15));
    expect(day.isSelected, isTrue);
    expect((day.joinsPrevious, day.joinsNext), (false, false));
  });

  testWidgets('a third tap starts a new range', (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));
    await tapDay(tester, DateTime(2026, 12, 8));

    expect(reports.last, (DateTime(2026, 12, 8), null));
    expect(controller.rangeEnd, isNull);
    expect(cell(tester, DateTime(2026, 12, 18)).joinsPrevious, isFalse);
    expect(cell(tester, DateTime(2026, 12, 22)).isSelected, isFalse);
  });

  testWidgets('a disabled day cannot be the start or the end', (tester) async {
    bool notThe20th(DateTime day) => day.day != 20;
    await tester.pumpWidget(rangeCalendar(isDayEnabled: notThe20th));

    await tapDay(tester, DateTime(2026, 12, 20));
    expect(reports, isEmpty);
    expect(controller.rangeStart, isNull);

    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 20));
    expect(reports, [(DateTime(2026, 12, 15), null)]);
    expect(controller.rangeEnd, isNull);
  });

  testWidgets('a disabled day in the middle stays in the range, faded',
      (tester) async {
    bool notThe20th(DateTime day) => day.day != 20;
    await tester.pumpWidget(rangeCalendar(isDayEnabled: notThe20th));
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));

    expect(reports.last, (DateTime(2026, 12, 15), DateTime(2026, 12, 22)));
    final disabled = cell(tester, DateTime(2026, 12, 20));
    expect(disabled.isEnabled, isFalse);
    expect((disabled.joinsPrevious, disabled.joinsNext), (true, true));
  });

  testWidgets('the range is cleared when its start becomes disabled',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));

    await tester.pumpWidget(
      rangeCalendar(isDayEnabled: (day) => day.day != 15),
    );
    await tester.pump();

    expect(controller.rangeStart, isNull);
    expect(controller.rangeEnd, isNull);
  });

  testWidgets('a range can cross months and stays after moving away and back',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 28));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tapDay(tester, DateTime(2027, 1, 6));

    expect(reports.last, (DateTime(2026, 12, 28), DateTime(2027, 1, 6)));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous month'));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    expect(cell(tester, DateTime(2026, 12, 28)).isSelected, isTrue);
    expect(cell(tester, DateTime(2026, 12, 31)).joinsNext, isTrue);
    // The faded January days at the end of the December grid are banded too.
    final faded = cell(tester, DateTime(2027, 1, 2));
    expect(faded.isOutsideMonth, isTrue);
    expect((faded.joinsPrevious, faded.joinsNext), (true, true));
  });

  testWidgets('tapping a faded day from the next month keeps the month',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 28));
    await tapDay(tester, DateTime(2027, 1, 2));

    expect(find.text('December 2026'), findsOneWidget);
    expect(reports.last, (DateTime(2026, 12, 28), DateTime(2027, 1, 2)));
  });

  testWidgets('the band is as tall as the circle and fills the cell',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));

    final cellWidth = tester.getSize(cellOf(DateTime(2026, 12, 18))).width;
    Size bandOf(DateTime day) => tester.getSize(find.descendant(
          of: cellOf(day),
          matching: find.byType(ColoredBox),
        ));

    // Days between: the whole cell, plus 1px into each neighbour.
    expect(bandOf(DateTime(2026, 12, 18)), Size(cellWidth + 2, 32));
    // Start and end: half the cell, on the side facing the range.
    expect(bandOf(DateTime(2026, 12, 15)), Size(cellWidth / 2 + 1, 32));
    expect(bandOf(DateTime(2026, 12, 22)), Size(cellWidth / 2 + 1, 32));
  });

  testWidgets('the band faces the right way in right-to-left languages',
      (tester) async {
    controller.selectRange(DateTime(2026, 12, 15), DateTime(2026, 12, 17));
    await tester.pumpWidget(wrap(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MarkdayCalendar(
          controller: controller,
          selectionMode: MarkdaySelectionMode.range,
        ),
      ),
    ));

    Rect bandOf(DateTime day) => tester.getRect(find.descendant(
          of: cellOf(day),
          matching: find.byType(ColoredBox),
        ));
    final start = tester.getRect(cellOf(DateTime(2026, 12, 15)));
    final end = tester.getRect(cellOf(DateTime(2026, 12, 17)));
    // The 15th is to the right of the 17th, so its band goes left.
    expect(start.left, greaterThan(end.left));
    expect(bandOf(DateTime(2026, 12, 15)).right, lessThan(start.right));
    expect(bandOf(DateTime(2026, 12, 17)).left, greaterThan(end.left));
  });

  testWidgets('the band runs on from Sunday to the next Monday',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    await tapDay(tester, DateTime(2026, 12, 10));
    await tapDay(tester, DateTime(2026, 12, 16));

    // 13 December 2026 is a Sunday.
    expect(DateTime(2026, 12, 13).weekday, DateTime.sunday);
    expect(cell(tester, DateTime(2026, 12, 13)).joinsNext, isTrue);
    expect(cell(tester, DateTime(2026, 12, 14)).joinsPrevious, isTrue);
  });

  testWidgets('the band still joins up when weeks start on Sunday',
      (tester) async {
    controller.selectRange(DateTime(2026, 12, 10), DateTime(2026, 12, 16));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      selectionMode: MarkdaySelectionMode.range,
      firstDayOfWeek: DateTime.sunday,
    )));

    // Saturday 12th ends a row and Sunday 13th starts the next one.
    final saturday = tester.getRect(cellOf(DateTime(2026, 12, 12)));
    final sunday = tester.getRect(cellOf(DateTime(2026, 12, 13)));
    expect(sunday.top, greaterThan(saturday.top));
    expect(cell(tester, DateTime(2026, 12, 12)).joinsNext, isTrue);
    expect(cell(tester, DateTime(2026, 12, 13)).joinsPrevious, isTrue);
  });

  testWidgets('onDaySelected is not called in range mode', (tester) async {
    var calls = 0;
    await tester.pumpWidget(rangeCalendar(onDaySelected: (_, __) => calls++));
    await tapDay(tester, DateTime(2026, 12, 15));
    await tapDay(tester, DateTime(2026, 12, 22));
    expect(calls, 0);
  });

  testWidgets('the start and end stand out in light and dark themes',
      (tester) async {
    for (final brightness in Brightness.values) {
      final theme = ThemeData(brightness: brightness);
      controller.selectRange(DateTime(2026, 12, 15), DateTime(2026, 12, 22));
      await tester.pumpWidget(rangeCalendar(theme: theme));
      // MaterialApp animates between themes.
      await tester.pumpAndSettle();

      final colors = theme.colorScheme;
      final circles = tester
          .widgetList<Container>(find.descendant(
            of: cellOf(DateTime(2026, 12, 15)),
            matching: find.byType(Container),
          ))
          .map((c) => (c.decoration as BoxDecoration?)?.color);
      expect(circles, contains(colors.primary));

      final band = tester
          .widgetList<ColoredBox>(find.descendant(
            of: cellOf(DateTime(2026, 12, 18)),
            matching: find.byType(ColoredBox),
          ))
          .map((b) => b.color);
      expect(band, [colors.primaryContainer]);
      expect(colors.primaryContainer, isNot(colors.primary));
    }
  });

  group('controller', () {
    test('selectRange swaps a backwards range and keeps the month', () {
      var notified = 0;
      controller.addListener(() => notified++);
      controller.selectRange(DateTime(2027, 2, 10, 9), DateTime(2027, 2, 3));

      expect(controller.rangeStart, DateTime(2027, 2, 3));
      expect(controller.rangeEnd, DateTime(2027, 2, 10));
      expect(controller.month, DateTime(2026, 12));
      expect(notified, 1);

      controller.selectRange(DateTime(2027, 2, 3), DateTime(2027, 2, 10));
      expect(notified, 1, reason: 'same range again');
    });

    test('selectDay and selectRange replace each other', () {
      controller.selectDay(DateTime(2026, 12, 5));
      controller.selectRange(DateTime(2026, 12, 10));
      expect(controller.selectedDay, isNull);
      expect(controller.rangeStart, DateTime(2026, 12, 10));

      controller.selectDay(DateTime(2026, 12, 5));
      expect(controller.selectedDay, DateTime(2026, 12, 5));
      expect(controller.rangeStart, isNull);
    });

    test('clearSelection clears the range', () {
      controller.selectRange(DateTime(2026, 12, 10), DateTime(2026, 12, 12));
      controller.clearSelection();
      expect(controller.rangeStart, isNull);
      expect(controller.rangeEnd, isNull);
    });

    testWidgets('code changes do not call onRangeSelected', (tester) async {
      await tester.pumpWidget(rangeCalendar());
      controller.selectRange(DateTime(2026, 12, 10), DateTime(2026, 12, 12));
      await tester.pump();
      expect(reports, isEmpty);
      expect(cell(tester, DateTime(2026, 12, 11)).joinsPrevious, isTrue);
    });
  });

  testWidgets('the range survives dropping an outside controller',
      (tester) async {
    await tester.pumpWidget(rangeCalendar());
    controller.selectRange(DateTime(2026, 12, 10), DateTime(2026, 12, 12));
    await tester.pump();

    await tester.pumpWidget(wrap(const MarkdayCalendar(
      selectionMode: MarkdaySelectionMode.range,
    )));
    expect(cell(tester, DateTime(2026, 12, 10)).isSelected, isTrue);
    expect(cell(tester, DateTime(2026, 12, 11)).joinsPrevious, isTrue);
  });

  group('switching selectionMode clears the selection', () {
    Widget calendar(MarkdaySelectionMode mode,
            {MarkdayController? controller}) =>
        wrap(MarkdayCalendar(
          controller: controller,
          initialMonth: DateTime(2026, 12),
          selectionMode: mode,
        ));

    for (final ownController in [true, false]) {
      testWidgets(
          'from range to single, with ${ownController ? 'an app' : 'its own'} controller',
          (tester) async {
        final given = ownController ? controller : null;
        await tester.pumpWidget(
            calendar(MarkdaySelectionMode.range, controller: given));
        await tapDay(tester, DateTime(2026, 12, 15));
        await tapDay(tester, DateTime(2026, 12, 22));

        await tester.pumpWidget(
            calendar(MarkdaySelectionMode.single, controller: given));
        // The band is gone in the very first frame.
        final middle = cell(tester, DateTime(2026, 12, 18));
        expect((middle.joinsPrevious, middle.joinsNext), (false, false));
        expect(cell(tester, DateTime(2026, 12, 15)).isSelected, isFalse);

        await tester.pump();
        if (ownController) {
          expect((controller.rangeStart, controller.rangeEnd), (null, null));
        }
      });
    }

    testWidgets('from single to range', (tester) async {
      await tester.pumpWidget(
          calendar(MarkdaySelectionMode.single, controller: controller));
      await tapDay(tester, DateTime(2026, 12, 15));
      expect(controller.selectedDay, DateTime(2026, 12, 15));

      await tester.pumpWidget(
          calendar(MarkdaySelectionMode.range, controller: controller));
      await tester.pump();
      expect(controller.selectedDay, isNull);
      expect(cell(tester, DateTime(2026, 12, 15)).isSelected, isFalse);
    });

    testWidgets('a rebuild in the same mode keeps the range', (tester) async {
      await tester.pumpWidget(rangeCalendar());
      await tapDay(tester, DateTime(2026, 12, 15));
      await tapDay(tester, DateTime(2026, 12, 22));
      await tester.pumpWidget(rangeCalendar());
      await tester.pump();
      expect(controller.rangeEnd, DateTime(2026, 12, 22));
    });
  });
}
