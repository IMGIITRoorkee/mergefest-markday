import 'package:markday/src/widgets/week_blocks.dart';
// ignore_for_file: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/week_bars.dart';

void main() {
  group('ensureVisibleColor', () {
    test('adjusts low-contrast indigo on a dark background to at least 3:1',
        () {
      const darkBg = Color(0xFF141218);
      const indigo = Color(0xFF3F51B5);

      final before = colorContrastRatio(indigo, darkBg);
      expect(before, lessThan(3.0));

      final adjusted = ensureVisibleColor(indigo, darkBg);
      final after = colorContrastRatio(adjusted, darkBg);
      expect(adjusted, isNot(indigo));
      expect(after, greaterThanOrEqualTo(3.0));
    });

    test('adjusts pale yellow on a light background to at least 3:1', () {
      const lightBg = Color(0xFFFEF7FF);
      const paleYellow = Color(0xFFFFF59D);

      final before = colorContrastRatio(paleYellow, lightBg);
      expect(before, lessThan(3.0));

      final adjusted = ensureVisibleColor(paleYellow, lightBg);
      final after = colorContrastRatio(adjusted, lightBg);
      expect(adjusted, isNot(paleYellow));
      expect(after, greaterThanOrEqualTo(3.0));
    });

    test(
        'blends translucent foreground onto background when measuring contrast',
        () {
      const white = Color(0xFFFFFFFF);
      final quarterIndigo = const Color(0xFF3F51B5).withOpacity(0.25);
      final sixtyIndigo = const Color(0xFF3F51B5).withOpacity(0.60);

      // 25% indigo on white is ~1.5:1 (not opaque 7.6:1).
      expect(colorContrastRatio(quarterIndigo, white), closeTo(1.46, 0.1));
      final adjustedQuarter = ensureVisibleColor(quarterIndigo, white);
      expect(adjustedQuarter.opacity, closeTo(0.25, 0.01));
      expect(
        colorContrastRatio(adjustedQuarter, white),
        greaterThan(colorContrastRatio(quarterIndigo, white)),
      );

      // 60% indigo on white starts below 3:1 and gets darkened until >= 3:1.
      expect(colorContrastRatio(sixtyIndigo, white), lessThan(3.0));
      final adjusted = ensureVisibleColor(sixtyIndigo, white);
      expect(adjusted.opacity, closeTo(0.60, 0.01));
      expect(colorContrastRatio(adjusted, white), greaterThanOrEqualTo(3.0));
    });

    test('leaves colours that already meet 3:1 contrast completely unchanged',
        () {
      const lightBg = Color(0xFFFFFFFF);
      const darkBg = Color(0xFF121212);
      const crimson = Color(0xFFB71C1C);
      const cyan = Color(0xFF4DD0E1);

      expect(colorContrastRatio(crimson, lightBg), greaterThanOrEqualTo(3.0));
      expect(ensureVisibleColor(crimson, lightBg), crimson);

      expect(colorContrastRatio(cyan, darkBg), greaterThanOrEqualTo(3.0));
      expect(ensureVisibleColor(cyan, darkBg), cyan);
    });
  });

  group('widget visibility across light and dark themes', () {
    testWidgets('dots, +N days, multi-day bars, and day events stay visible',
        (tester) async {
      const paleYellow = Color(0xFFFFF59D);
      final day = DateTime(2026, 6, 10);
      final events = [
        MarkdayEvent(title: 'Yellow 1', date: day, color: paleYellow),
        MarkdayEvent(title: 'Yellow 2', date: day, color: paleYellow),
        MarkdayEvent(title: 'Yellow 3', date: day, color: paleYellow),
        MarkdayEvent(title: 'Yellow 4', date: day, color: paleYellow),
        MarkdayEvent(
          title: 'Multi-day yellow',
          date: DateTime(2026, 6, 15),
          end: DateTime(2026, 6, 17),
          color: paleYellow,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: Column(
              children: [
                MarkdayCalendar(
                  initialMonth: DateTime(2026, 6),
                  events: events,
                ),
                MarkdayDayEvents(
                  day: day,
                  events: events.take(1).toList(),
                ),
              ],
            ),
          ),
        ),
      );

      final surface = ThemeData.light().colorScheme.surface;

      // Calendar dot colour meets >= 3:1 contrast against surface
      final dot = tester.widget<MarkerDot>(find.byType(MarkerDot).first);
      expect(
        colorContrastRatio(dot.color, surface),
        greaterThanOrEqualTo(3.0),
      );

      // "+1" overflow label meets >= 3:1 contrast against surface
      final plusText = tester.widget<Text>(find.text('+1'));
      expect(
        colorContrastRatio(plusText.style!.color!, surface),
        greaterThanOrEqualTo(3.0),
      );

      // Multi-day bar colour meets >= 3:1 contrast and its text meets >= 4.5:1
      final bar = tester.widget<EventBar>(find.byType(EventBar).first);
      expect(
        colorContrastRatio(bar.color, surface),
        greaterThanOrEqualTo(3.0),
      );
      final barText = tester.widget<Text>(find.text('Multi-day yellow'));
      expect(
        colorContrastRatio(barText.style!.color!, bar.color),
        greaterThanOrEqualTo(4.5),
      );

      // DayEvents row CircleAvatar meets >= 3:1 contrast against surface
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(
        colorContrastRatio(avatar.backgroundColor!, surface),
        greaterThanOrEqualTo(3.0),
      );
    });

    testWidgets('dimPastDays keeps past dots faded after contrast adjustment',
        (tester) async {
      const darkIndigo = Color(0xFF3F51B5);
      final pastDay = DateTime(2020, 1, 10);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: MarkdayCalendar(
              initialMonth: DateTime(2020, 1),
              dimPastDays: true,
              events: [
                MarkdayEvent(
                  title: 'Past assessment',
                  date: pastDay,
                  color: darkIndigo,
                ),
              ],
            ),
          ),
        ),
      );

      final pastCell = find.ancestor(
        of: find.text('10'),
        matching: find.byType(DayCell),
      );
      final dot = tester.widget<MarkerDot>(
        find.descendant(of: pastCell, matching: find.byType(MarkerDot)),
      );
      // Faded alpha (97) is preserved after adjusting the base colour.
      expect(dot.color.alpha, 97);
    });

    testWidgets(
      'MarkdayWeekView adjusts low-contrast colours and keeps text >= 4.5 across dark/light themes and alpha',
      (tester) async {
        const darkIndigo = Color(0xFF3F51B5);
        const paleYellow = Color(0xFFFFF59D);
        final translucentIndigo = darkIndigo.withAlpha(180);
        final day = DateTime(2020, 1, 8);

        // Dark theme: low-contrast indigo all-day bar + timed blocks + translucent alpha
        final darkTheme = ThemeData.dark();
        final darkSurface = darkTheme.colorScheme.surface;
        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: SizedBox(
                width: 800,
                height: 600,
                child: MarkdayWeekView(
                  initialWeek: day,
                  events: [
                    MarkdayEvent(
                      title: 'All-day indigo',
                      date: day,
                      end: DateTime(2020, 1, 9),
                      color: darkIndigo,
                    ),
                    MarkdayEvent(
                      title: 'Timed indigo',
                      date: DateTime(2020, 1, 8, 9, 0),
                      end: DateTime(2020, 1, 8, 10, 0),
                      color: darkIndigo,
                    ),
                    MarkdayEvent(
                      title: 'Translucent block',
                      date: DateTime(2020, 1, 8, 11, 0),
                      end: DateTime(2020, 1, 8, 12, 0),
                      color: translucentIndigo,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final bar = tester.widget<EventBar>(find.byType(EventBar).first);
        expect(colorContrastRatio(bar.color, darkSurface),
            greaterThanOrEqualTo(3.0));
        final barText = tester.widget<Text>(find.text('All-day indigo'));
        expect(
          colorContrastRatio(barText.style!.color!, bar.color),
          greaterThanOrEqualTo(4.5),
        );

        for (final label in ['Timed indigo', 'Translucent block']) {
          final blockFinder = find.ancestor(
            of: find.text(label),
            matching: find.byType(WeekEventBlock),
          );
          final mat = tester.widget<Material>(
            find
                .descendant(of: blockFinder, matching: find.byType(Material))
                .first,
          );
          expect(colorContrastRatio(mat.color!, darkSurface),
              greaterThanOrEqualTo(3.0));
          final txt = tester.widget<Text>(find.text(label));
          final renderedBg = mat.color!.opacity < 1.0
              ? Color.alphaBlend(mat.color!, darkSurface)
              : mat.color!;
          expect(
            colorContrastRatio(txt.style!.color!, renderedBg),
            greaterThanOrEqualTo(4.5),
          );
        }

        // Light theme: pale yellow on light surface
        final lightTheme = ThemeData.light();
        final lightSurface = lightTheme.colorScheme.surface;
        await tester.pumpWidget(
          MaterialApp(
            theme: lightTheme,
            home: Scaffold(
              body: SizedBox(
                width: 800,
                height: 600,
                child: MarkdayWeekView(
                  initialWeek: day,
                  events: [
                    MarkdayEvent(
                      title: 'All-day yellow',
                      date: day,
                      end: DateTime(2020, 1, 9),
                      color: paleYellow,
                    ),
                    MarkdayEvent(
                      title: 'Timed yellow',
                      date: DateTime(2020, 1, 8, 9, 0),
                      end: DateTime(2020, 1, 8, 10, 0),
                      color: paleYellow,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final lightBar = tester.widget<EventBar>(find.byType(EventBar).first);
        expect(colorContrastRatio(lightBar.color, lightSurface),
            greaterThanOrEqualTo(3.0));
        final lightBarText = tester.widget<Text>(find.text('All-day yellow'));
        expect(
          colorContrastRatio(lightBarText.style!.color!, lightBar.color),
          greaterThanOrEqualTo(4.5),
        );

        final lightBlockFinder = find.ancestor(
          of: find.text('Timed yellow'),
          matching: find.byType(WeekEventBlock),
        );
        final lightMat = tester.widget<Material>(
          find
              .descendant(of: lightBlockFinder, matching: find.byType(Material))
              .first,
        );
        expect(colorContrastRatio(lightMat.color!, lightSurface),
            greaterThanOrEqualTo(3.0));
        final lightTxt = tester.widget<Text>(find.text('Timed yellow'));
        expect(
          colorContrastRatio(lightTxt.style!.color!, lightMat.color!),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });
}
