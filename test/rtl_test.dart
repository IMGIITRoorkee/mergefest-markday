import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/week_bars.dart';

void main() {
  testWidgets('mirrors the days, dots and arrows right to left',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: MarkdayCalendar(
            initialMonth: DateTime(2026, 12),
            events: [
              MarkdayEvent(
                title: 'OA',
                date: DateTime(2026, 12, 10),
                color: Colors.red,
              ),
              MarkdayEvent(
                title: 'Test',
                date: DateTime(2026, 12, 10),
                color: Colors.blue,
              ),
            ],
          ),
        ),
      ),
    ));
    double x(Finder finder) => tester.getCenter(finder).dx;

    // Monday 7 December is on the right of Sunday the 13th.
    expect(x(find.text('7')), greaterThan(x(find.text('13'))));
    expect(x(find.text('M')), x(find.text('7')));

    final dots = find.byType(MarkerDot);
    expect(tester.widget<MarkerDot>(dots.first).color, Colors.red);
    expect(x(dots.first), greaterThan(x(dots.last)));

    final previous = find.byTooltip('Previous month');
    final next = find.byTooltip('Next month');
    expect(x(previous), greaterThan(x(next)));
    for (final (button, icon) in [
      (previous, Icons.chevron_left),
      (next, Icons.chevron_right),
    ]) {
      expect(
        find.descendant(of: button, matching: find.byIcon(icon)),
        findsOneWidget,
      );
      // Flutter flips these icons right to left.
      expect(icon.matchTextDirection, isTrue);
    }

    await tester.tap(next);
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);
  });

  testWidgets('keeps the gap between the dots and +N in both directions',
      (tester) async {
    Future<double> gap(TextDirection direction) async {
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              events: [
                for (var i = 0; i < 4; i++)
                  MarkdayEvent(title: 'Event $i', date: DateTime(2026, 12, 10)),
              ],
            ),
          ),
        ),
      ));
      final dot = tester.getRect(find.byType(MarkerDot).last);
      final extra = tester.getRect(find.text('+1'));
      // +N follows the dots, so it is on the right in LTR and on the left in
      // RTL.
      return direction == TextDirection.ltr
          ? extra.left - dot.right
          : dot.left - extra.right;
    }

    final ltr = await gap(TextDirection.ltr);
    final rtl = await gap(TextDirection.rtl);

    // 1px of padding around the dot plus the 2px gap before +N.
    expect(ltr, closeTo(3, 0.01));
    expect(rtl, closeTo(3, 0.01));
  });

  testWidgets('uses the locale for day numbers and tooltips', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      // ignore: deprecated_member_use
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    ));
    await tester.pumpAndSettle();
    final localizations = MaterialLocalizations.of(
      tester.element(find.byType(MarkdayCalendar)),
    );

    expect(find.text('۱۵'), findsOneWidget);
    expect(
      find.byTooltip(localizations.previousMonthTooltip),
      findsOneWidget,
    );
    expect(find.byTooltip(localizations.nextMonthTooltip), findsOneWidget);
  });

  testWidgets('mirrors multi-day event bars right to left', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: MarkdayCalendar(
            initialMonth: DateTime(2026, 12),
            events: [
              MarkdayEvent(
                title: 'Hiring drive',
                date: DateTime(2026, 12, 7, 9),
                end: DateTime(2026, 12, 9, 18),
              ),
            ],
          ),
        ),
      ),
    ));

    final barRect = tester.getRect(find.byType(EventBar));
    final monCenter = tester.getCenter(find.text('7')).dx;
    final wedCenter = tester.getCenter(find.text('9')).dx;
    final thuCenter = tester.getCenter(find.text('10')).dx;

    expect(barRect.right, greaterThan(monCenter));
    expect(barRect.left, lessThan(wedCenter));
    expect(barRect.left, greaterThan(thuCenter));
  });
}
