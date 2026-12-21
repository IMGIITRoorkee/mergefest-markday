import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

void main() {
  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'shows all 12 months, marks today, and marks single, multi-day and recurring events',
    (tester) async {
      setViewport(tester, const Size(1200, 1200));

      final events = [
        // Single-day event.
        MarkdayEvent(
          title: 'Single OA',
          date: DateTime(2026, 1, 10, 14),
        ),
        // Multi-day event crossing a month boundary (Jan 30 to Feb 2).
        MarkdayEvent(
          title: 'Hiring drive',
          date: DateTime(2026, 1, 30, 9),
          end: DateTime(2026, 2, 2, 18),
        ),
        // Multi-day event ending at exact midnight: Mar 7 is excluded.
        MarkdayEvent(
          title: 'Two-day camp',
          date: DateTime(2026, 3, 5, 9),
          end: DateTime(2026, 3, 7, 0, 0),
        ),
        // Weekly recurring event: Apr 6, Apr 13, Apr 20.
        MarkdayEvent(
          title: 'Weekly test',
          date: DateTime(2026, 4, 6, 10),
          recurrence: MarkdayRecurrence(
            frequency: MarkdayFrequency.weekly,
            count: 3,
          ),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayYear(
              initialYear: 2026,
              today: DateTime(2026, 6, 15),
              events: events,
            ),
          ),
        ),
      );

      // All 12 months are rendered.
      for (var m = 1; m <= 12; m++) {
        expect(
          find.byKey(ValueKey('markday_year_month_2026_$m')),
          findsOneWidget,
        );
      }

      // Today is marked.
      expect(
        find.byKey(const ValueKey('markday_year_today_2026_6_15')),
        findsOneWidget,
      );

      // Single-day event is marked; neighbor is not.
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_1_10')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_1_11')),
        findsNothing,
      );

      // Multi-day event marks every covered day across Jan -> Feb.
      for (final key in [
        'markday_year_mark_2026_1_30',
        'markday_year_mark_2026_1_31',
        'markday_year_mark_2026_2_1',
        'markday_year_mark_2026_2_2',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_1_29')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_2_3')),
        findsNothing,
      );

      // Midnight end date is excluded.
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_3_5')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_3_6')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_3_7')),
        findsNothing,
      );

      // Recurring occurrences are marked; after count ends they are not.
      for (final day in [6, 13, 20]) {
        expect(
          find.byKey(ValueKey('markday_year_mark_2026_4_$day')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const ValueKey('markday_year_mark_2026_4_27')),
        findsNothing,
      );
    },
  );

  testWidgets(
      'tapping a month calls onMonthSelected and year header switches years',
      (tester) async {
    setViewport(tester, const Size(1200, 1200));
    DateTime? picked;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayYear(
            initialYear: 2026,
            today: DateTime(2026, 6, 15),
            onMonthSelected: (month) => picked = month,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('markday_year_month_2026_3')));
    await tester.pump();
    expect(picked, DateTime(2026, 3));

    // Move to next year and tap January.
    await tester.tap(find.byTooltip('Next year'));
    await tester.pump();
    expect(find.text('2027'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('markday_year_month_2027_1')));
    await tester.pump();
    expect(picked, DateTime(2027, 1));

    // Today button jumps back to 2026.
    await tester.tap(find.byKey(const Key('year_today_button')));
    await tester.pump();
    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('follows firstDayOfWeek', (tester) async {
    setViewport(tester, const Size(1200, 1200));

    Future<void> pumpWith(int firstDayOfWeek) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdayYear(
              initialYear: 2026,
              firstDayOfWeek: firstDayOfWeek,
            ),
          ),
        ),
      );
    }

    // In January 2026, the 4th is Sunday and the 5th is Monday.
    await pumpWith(DateTime.monday);
    final janMon = find.byKey(const ValueKey('markday_year_month_2026_1'));
    expect(
      tester
          .getCenter(find.descendant(of: janMon, matching: find.text('4')))
          .dx,
      greaterThan(
        tester
            .getCenter(find.descendant(of: janMon, matching: find.text('5')))
            .dx,
      ),
    );

    await pumpWith(DateTime.sunday);
    final janSun = find.byKey(const ValueKey('markday_year_month_2026_1'));
    expect(
      tester
          .getCenter(find.descendant(of: janSun, matching: find.text('4')))
          .dx,
      lessThan(
        tester
            .getCenter(find.descendant(of: janSun, matching: find.text('5')))
            .dx,
      ),
    );
  });

  testWidgets('mirrors months and days right to left in RTL', (tester) async {
    setViewport(tester, const Size(1200, 1200));

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MarkdayYear(initialYear: 2026),
          ),
        ),
      ),
    );

    final jan = find.byKey(const ValueKey('markday_year_month_2026_1'));
    final feb = find.byKey(const ValueKey('markday_year_month_2026_2'));
    expect(tester.getCenter(jan).dx, greaterThan(tester.getCenter(feb).dx));

    // Monday 5 Jan is to the right of Sunday 11 Jan in RTL.
    final mon = find.descendant(of: jan, matching: find.text('5'));
    final sun = find.descendant(of: jan, matching: find.text('11'));
    expect(tester.getCenter(mon).dx, greaterThan(tester.getCenter(sun).dx));
  });

  testWidgets('fits phone and desktop widths without overflow', (tester) async {
    // Narrow phone screen (2 columns).
    setViewport(tester, const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayYear(
            initialYear: 2026,
            today: DateTime(2026, 2, 10),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final janPhone = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_1')));
    final febPhone = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_2')));
    final marPhone = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_3')));
    expect(janPhone.dy, closeTo(febPhone.dy, 0.01));
    expect(marPhone.dy, greaterThan(janPhone.dy));

    // Wide desktop window (4 columns).
    setViewport(tester, const Size(1280, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayYear(
            initialYear: 2026,
            today: DateTime(2026, 2, 10),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final janDesk = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_1')));
    final aprDesk = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_4')));
    final mayDesk = tester
        .getTopLeft(find.byKey(const ValueKey('markday_year_month_2026_5')));
    expect(janDesk.dy, closeTo(aprDesk.dy, 0.01));
    expect(mayDesk.dy, greaterThan(janDesk.dy));
  });

  testWidgets('adjusts a pale event colour so its dot stays visible',
      (tester) async {
    setViewport(tester, const Size(1200, 1200));
    const pale = Color(0xFFFFFDE7);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1B435E),
            brightness: Brightness.light,
          ),
        ),
        home: Scaffold(
          body: MarkdayYear(
            initialYear: 2026,
            today: DateTime(2026, 6, 15),
            events: [
              MarkdayEvent(
                title: 'Pale event',
                date: DateTime(2026, 1, 10, 14),
                color: pale,
              ),
            ],
          ),
        ),
      ),
    );

    final card = tester.widget<Material>(
      find.byKey(const ValueKey('markday_year_month_2026_1')),
    );
    final dot = tester.widget<Container>(
      find.byKey(const ValueKey('markday_year_mark_2026_1_10')),
    );
    final dotColor = (dot.decoration! as BoxDecoration).color!;
    final surface = card.color!;

    expect(dotColor, isNot(pale));
    expect(dotColor, ensureVisibleColor(pale, surface));
    expect(colorContrastRatio(dotColor, surface), greaterThanOrEqualTo(3.0));
  });
}
