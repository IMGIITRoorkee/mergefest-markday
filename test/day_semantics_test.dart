import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

MarkdayEvent event(int day, {int? lastDay}) => MarkdayEvent(
      title: 'Test $day',
      date: DateTime(2020, 12, day, 9),
      end: lastDay == null ? null : DateTime(2020, 12, lastDay, 18),
    );

/// The semantics of the one day whose label starts with [date].
SemanticsData day(WidgetTester tester, String date) => tester
    .getSemantics(find.bySemanticsLabel(RegExp('^$date')))
    .getSemanticsData();

// Deprecated, but its replacement isn't in Flutter 3.24.
bool has(SemanticsData data, SemanticsFlag flag) =>
    // ignore: deprecated_member_use
    data.hasFlag(flag);

void main() {
  testWidgets('reads the full date and counts dot and bar events',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2020, 12),
      events: [event(15), event(15, lastDay: 16)],
    )));

    expect(day(tester, 'Tuesday, December 15, 2020').label,
        'Tuesday, December 15, 2020, 2 events');
    expect(day(tester, 'Wednesday, December 16, 2020').label,
        'Wednesday, December 16, 2020, 1 event');
    expect(day(tester, 'Thursday, December 17, 2020').label,
        'Thursday, December 17, 2020');
    // The bar titles are not read on their own.
    expect(find.bySemanticsLabel(RegExp('Test 15')), findsNothing);

    semantics.dispose();
  });

  testWidgets('labels days in the continuous calendar', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = MarkdayController(initialMonth: DateTime(2020, 12));
    addTearDown(controller.dispose);
    await tester.pumpWidget(wrap(MarkdayContinuousCalendar(
      controller: controller,
      firstMonth: DateTime(2020, 12),
      lastMonth: DateTime(2020, 12),
      events: [event(15), event(15, lastDay: 16)],
    )));

    expect(day(tester, 'Tuesday, December 15, 2020').label,
        'Tuesday, December 15, 2020, 2 events');
    expect(day(tester, 'Wednesday, December 16, 2020').label,
        'Wednesday, December 16, 2020, 1 event');

    semantics.dispose();
  });

  testWidgets('exposes selected as a state, and can be tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2020, 12),
    )));
    const date = 'Tuesday, December 15, 2020';
    expect(has(day(tester, date), SemanticsFlag.isSelected), isFalse);
    expect(has(day(tester, date), SemanticsFlag.isButton), isTrue);
    expect(day(tester, date).hasAction(SemanticsAction.tap), isTrue);

    await tester.tap(find.bySemanticsLabel(date));
    await tester.pumpAndSettle();

    expect(has(day(tester, date), SemanticsFlag.isSelected), isTrue);
    expect(day(tester, date).label, date);

    semantics.dispose();
  });

  testWidgets('marks every day of a range as selected', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = MarkdayController(initialMonth: DateTime(2020, 12));
    addTearDown(controller.dispose);
    controller.selectRange(DateTime(2020, 12, 14), DateTime(2020, 12, 16));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      selectionMode: MarkdaySelectionMode.range,
    )));

    expect(
      has(day(tester, 'Tuesday, December 15, 2020'), SemanticsFlag.isSelected),
      isTrue,
    );

    semantics.dispose();
  });

  testWidgets('a disabled day cannot be tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2020, 12),
      isDayEnabled: (day) => day.day != 15,
    )));

    final data = day(tester, 'Tuesday, December 15, 2020');
    expect(has(data, SemanticsFlag.isEnabled), isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);

    semantics.dispose();
  });

  testWidgets('marks today in the app language', (tester) async {
    final semantics = tester.ensureSemantics();
    const locale = Locale('fr');
    await tester.pumpWidget(const MaterialApp(
      locale: locale,
      supportedLocales: [locale],
      // ignore: deprecated_member_use
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: MarkdayCalendar()),
    ));
    final localizations =
        MaterialLocalizations.of(tester.element(find.byType(MarkdayCalendar)));
    final today = localizations.formatFullDate(DateTime.now());

    expect(
      day(tester, today).label,
      '$today, ${localizations.currentDateLabel}',
    );

    semantics.dispose();
  });
}
