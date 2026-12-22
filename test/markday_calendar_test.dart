import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/month_year_picker.dart';
import 'package:markday/src/widgets/week_bars.dart';
import 'package:markday/src/widgets/month_header.dart';
import 'package:flutter/semantics.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('month header exposes accessible button semantics and hint',
      (tester) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthHeader(
            month: DateTime(2026, 12),
            onPrevious: () {},
            onNext: () {},
            onMonthTap: () {},
            onToday: () {},
          ),
        ),
      ),
    );

    final header = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.hint == 'Choose month and year',
      ),
    );

    final headerData = header.getSemanticsData();

    expect(header.label, 'December 2026');
    expect(header.hint, 'Choose month and year');
    // ignore: deprecated_member_use
    expect(headerData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(headerData.hasFlag(SemanticsFlag.isEnabled), isTrue);
    expect(headerData.hasAction(SemanticsAction.tap), isTrue);

    // Rebuild with the month button disabled.
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthHeader(
            month: DateTime(2026, 12),
            onPrevious: () {},
            onNext: () {},
            onMonthTap: null,
            onToday: () {},
          ),
        ),
      ),
    );

    final disabledHeader = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.hint == 'Choose month and year',
      ),
    );

    final disabledHeaderData = disabledHeader.getSemanticsData();

    // ignore: deprecated_member_use
    expect(disabledHeaderData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(disabledHeaderData.hasFlag(SemanticsFlag.isEnabled), isFalse);
    expect(disabledHeaderData.hasAction(SemanticsAction.tap), isFalse);

    semantics.dispose();
  });

  testWidgets('month/year picker displays all 12 months initially',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    for (final month in [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ]) {
      expect(find.text(month), findsOneWidget);
    }

    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets(
      'month picker works with en_IN locale without intl initialization',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en', 'IN'),
        home: Scaffold(
          body: Material(
            child: MonthYearPicker(
              initialMonth: DateTime(2026, 12),
              isMonthEnabled: (_) => true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    expect(find.text('Jan'), findsOneWidget);
  });

  testWidgets('opens year selection when the year heading is tapped',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2026'));
    await tester.pump();

    expect(find.text('2025 – 2036'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('selecting a year returns to month selection mode',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2026'));
    await tester.pump();

    await tester.tap(find.text('2030'));
    await tester.pump();

    expect(find.text('2030'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    expect(find.text('2025 – 2036'), findsNothing);
  });

  testWidgets('selecting a month closes the picker and returns that month',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();

    expect(selectedMonth, DateTime(2026, 1));
    expect(find.text('Dec'), findsNothing);
  });

  testWidgets('disabled months cannot be selected', (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (month) => month.month >= 3,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();

    expect(selectedMonth, isNull);
    expect(find.text('Jan'), findsOneWidget);
  });

  testWidgets('year navigation moves between 12-year groups', (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    expect(find.text('2025 – 2036'), findsOneWidget);

    await tester.tap(find.byTooltip('Next 12 years'));
    await tester.pumpAndSettle();

    expect(find.text('2037 – 2048'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous 12 years'));
    await tester.pumpAndSettle();

    expect(find.text('2025 – 2036'), findsOneWidget);
  });

  testWidgets('year navigation supports the initial 1 to 8 year group',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(5, 6),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();

    expect(find.text('1 – 8'), findsOneWidget);

    for (var year = 1; year <= 8; year++) {
      expect(find.text('$year'), findsOneWidget);
    }

    final previousButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Previous 12 years'),
        matching: find.byType(IconButton),
      ),
    );

    final nextButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Next 12 years'),
        matching: find.byType(IconButton),
      ),
    );

    expect(previousButton.onPressed, isNull);
    expect(nextButton.onPressed, isNotNull);
    await tester.tap(find.byTooltip('Next 12 years'));
    await tester.pumpAndSettle();

    expect(find.text('9 – 20'), findsOneWidget);
  });

  testWidgets('shows the initial month and moves between months',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    );
    expect(find.text('December 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('years without any enabled months cannot be selected',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (month) => month.year == 2026,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    // 2025 has no enabled months.
    expect(find.text('2025'), findsOneWidget);

    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();

    // The picker must remain in year selection mode.
    expect(find.text('2025 – 2036'), findsOneWidget);
  });

  testWidgets('dismissing picker does not return a selected month',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    // Tap outside the dialog.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(selectedMonth, isNull);
    expect(find.text('Open picker'), findsOneWidget);
  });

  testWidgets('returns the selected month after changing the year',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2030'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mar'));
    await tester.pumpAndSettle();

    expect(selectedMonth, DateTime(2030, 3));
  });

  testWidgets('year navigation respects the maximum year 9999', (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(9999, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('9999'));
    await tester.pumpAndSettle();

    expect(find.text('9993 – 9999'), findsOneWidget);

    final nextButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Next 12 years'),
        matching: find.byType(IconButton),
      ),
    );

    expect(nextButton.onPressed, isNull);

    await tester.tap(find.byTooltip('Previous 12 years'));
    await tester.pumpAndSettle();

    expect(find.text('9981 – 9992'), findsOneWidget);
  });

  testWidgets('year navigation respects the minimum year 1', (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(1, 6),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();

    expect(find.text('1 – 8'), findsOneWidget);

    final previousButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Previous 12 years'),
        matching: find.byType(IconButton),
      ),
    );

    expect(previousButton.onPressed, isNull);
  });

  testWidgets('respects first and last month boundaries', (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 6),
                  isMonthEnabled: (month) {
                    final firstMonth = DateTime(2026, 3);
                    final lastMonth = DateTime(2026, 8);

                    return !month.isBefore(firstMonth) &&
                        !month.isAfter(lastMonth);
                  },
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    // February is before the allowed range.
    await tester.tap(find.text('Feb'));
    await tester.pumpAndSettle();

    expect(selectedMonth, isNull);
    expect(find.text('Feb'), findsOneWidget);

    // August is the final allowed month.
    await tester.tap(find.text('Aug'));
    await tester.pumpAndSettle();

    expect(selectedMonth, DateTime(2026, 8));
  });

  testWidgets('system back dismisses picker without selecting a month',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(selectedMonth, isNull);
    expect(find.text('Open picker'), findsOneWidget);
  });

  testWidgets('selecting a month from the calendar picker updates calendar',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
        ),
      ),
    );

    expect(find.text('December 2026'), findsOneWidget);

    // Open the picker from the calendar header.
    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();

    // Select January.
    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();

    // The actual calendar should now display January 2026.
    expect(find.text('January 2026'), findsOneWidget);
    expect(find.text('December 2026'), findsNothing);
  });

  testWidgets('month mode year arrows navigate between years', (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 6),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    expect(find.text('2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();

    expect(find.text('2027'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous year'));
    await tester.pumpAndSettle();

    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('header displays the currently browsed month and year',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    expect(find.text('December 2026'), findsOneWidget);

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2030'));
    await tester.pumpAndSettle();

    expect(find.text('December 2030'), findsOneWidget);
  });

  testWidgets('header is disabled when displayed month exceeds lastMonth',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (month) => !month.isAfter(DateTime(2027, 3)),
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    // Browse to 2027.
    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();

    expect(find.text('December 2027'), findsOneWidget);

    // The December 2027 header must be disabled.
    final headerText = find.text('December 2027');

    final header = tester.widget<Semantics>(
      find
          .ancestor(
            of: headerText,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.button == true,
            ),
          )
          .first,
    );

    expect(header.properties.button, isTrue);
    expect(header.properties.enabled, isFalse);
    final headerTextWidget = tester.widget<Text>(headerText);
    final expectedDisabledColor = Theme.of(tester.element(headerText))
        .colorScheme
        .onPrimary
        .withAlpha(97);

    expect(headerTextWidget.style?.color, expectedDisabledColor);

    // Tapping the disabled header must not open year selection
    // or close the picker.
    await tester.tap(headerText);
    await tester.pumpAndSettle();

    expect(find.text('December 2027'), findsOneWidget);
    expect(find.text('2025 – 2036'), findsNothing);
    expect(selectedMonth, isNull);
  });

  testWidgets('selected month is highlighted only in its original year',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    final primaryContainer =
        Theme.of(tester.element(find.byType(MonthYearPicker)))
            .colorScheme
            .primaryContainer;

    // December 2026 should initially be highlighted.
    var decemberCell = find
        .ancestor(
          of: find.text('Dec'),
          matching: find.byType(Container),
        )
        .first;

    var decoration =
        tester.widget<Container>(decemberCell).decoration! as BoxDecoration;

    expect(decoration.color, primaryContainer);

    // Browse to 2027.
    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();

    // December 2027 must not be highlighted.
    decemberCell = find
        .ancestor(
          of: find.text('Dec'),
          matching: find.byType(Container),
        )
        .first;

    decoration =
        tester.widget<Container>(decemberCell).decoration! as BoxDecoration;

    expect(decoration.color, isNull);
  });

  testWidgets('month picker exposes accessible semantics for title and months',
      (tester) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    final header = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'December 2026' &&
            widget.properties.button == true &&
            widget.properties.selected == null,
      ),
    );

    final headerData = header.getSemanticsData();

    expect(header.label, 'December 2026');
    expect(headerData.hasAction(SemanticsAction.tap), isTrue);
    // ignore: deprecated_member_use
    expect(headerData.hasFlag(SemanticsFlag.isButton), isTrue);

    final december = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'December 2026' &&
            widget.properties.selected == true,
      ),
    );

    final decemberData = december.getSemanticsData();

    expect(december.label, 'December 2026');
    expect(decemberData.hasAction(SemanticsAction.tap), isTrue);
    // ignore: deprecated_member_use
    expect(decemberData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(decemberData.hasFlag(SemanticsFlag.isSelected), isTrue);
    // ignore: deprecated_member_use
    final isInGroup = decemberData.hasFlag(
      SemanticsFlag.isInMutuallyExclusiveGroup,
    );
    expect(isInGroup, isTrue);

    final january = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'January 2026',
      ),
    );

    final januaryData = january.getSemanticsData();

    // ignore: deprecated_member_use
    expect(januaryData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(januaryData.hasFlag(SemanticsFlag.isSelected), isFalse);

    semantics.dispose();
  });

  testWidgets('year picker exposes accessible semantics for year cells',
      (tester) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    // Open the year grid.
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    // Check the selected year.
    final selectedYear = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '2026' &&
            widget.properties.selected == true,
      ),
    );

    final selectedYearData = selectedYear.getSemanticsData();

    expect(selectedYear.label, '2026');
    // ignore: deprecated_member_use
    expect(selectedYearData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(selectedYearData.hasFlag(SemanticsFlag.isEnabled), isTrue);
    // ignore: deprecated_member_use
    expect(selectedYearData.hasFlag(SemanticsFlag.isSelected), isTrue);
    // ignore: deprecated_member_use
    final isInGroup = selectedYearData.hasFlag(
      SemanticsFlag.isInMutuallyExclusiveGroup,
    );
    expect(isInGroup, isTrue);

    // Check another enabled year.
    final otherYear = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == '2027',
      ),
    );

    final otherYearData = otherYear.getSemanticsData();

    // ignore: deprecated_member_use
    expect(otherYearData.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(otherYearData.hasFlag(SemanticsFlag.isEnabled), isTrue);
    // ignore: deprecated_member_use
    expect(otherYearData.hasFlag(SemanticsFlag.isSelected), isFalse);

    // Select 2027.
    await tester.tap(find.text('2027'));
    await tester.pumpAndSettle();

    expect(find.text('December 2027'), findsOneWidget);

    semantics.dispose();
  });

  testWidgets('tapping header in month view returns displayed month and year',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2030'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('December 2030'));
    await tester.pumpAndSettle();

    expect(selectedMonth, DateTime(2030, 12));
    expect(find.text('Open picker'), findsOneWidget);
  });

  testWidgets('tapping header in year view returns displayed month and year',
      (tester) async {
    DateTime? selectedMonth;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selectedMonth = await showDialog<DateTime>(
                context: context,
                builder: (_) => MonthYearPicker(
                  initialMonth: DateTime(2026, 12),
                  isMonthEnabled: (_) => true,
                ),
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();

    expect(selectedMonth, DateTime(2026, 12));
    expect(find.text('Open picker'), findsOneWidget);
  });

  testWidgets('year range navigation does not change the header year',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next 12 years'));
    await tester.pumpAndSettle();

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('2037 – 2048'), findsOneWidget);
  });

  testWidgets(
      'reopening year selection highlights the most recently selected year',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Material(
          child: MonthYearPicker(
            initialMonth: DateTime(2026, 12),
            isMonthEnabled: (_) => true,
          ),
        ),
      ),
    );

    // Open year selection.
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    // Select 2032.
    await tester.tap(find.text('2032'));
    await tester.pumpAndSettle();

    // Open year selection again.
    await tester.tap(find.text('2032'));
    await tester.pumpAndSettle();

    // 2032 should be highlighted, not the original year 2026.
    final selectedYear = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('2032'),
            matching: find.byType(Container),
          )
          .first,
    );

    final decoration = selectedYear.decoration as BoxDecoration;

    expect(
        decoration.color,
        Theme.of(tester.element(find.text('2032')))
            .colorScheme
            .primaryContainer);
  });

  testWidgets('puts a dot under each event, at most three per day',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
          MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 10, 14)),
          for (var i = 0; i < 4; i++)
            MarkdayEvent(title: 'Interview $i', date: DateTime(2026, 12, 20)),
          // Not in the December grid, which ends on 3 January.
          MarkdayEvent(title: 'Later', date: DateTime(2027, 1, 5)),
        ],
      )),
    );

    // Two dots on the 10th, and three (not four) on the 20th.
    expect(find.byType(MarkerDot), findsNWidgets(5));
  });

  group('+N for extra events', () {
    Widget calendarWith(Map<int, int> eventsPerDay) => wrap(
          MarkdayCalendar(
            initialMonth: DateTime(2026, 12),
            events: [
              for (final entry in eventsPerDay.entries)
                for (var i = 0; i < entry.value; i++)
                  MarkdayEvent(
                    title: 'Event $i',
                    date: DateTime(2026, 12, entry.key, 9 + i),
                  ),
            ],
          ),
        );

    testWidgets('shows how many events the dots leave out', (tester) async {
      await tester.pumpWidget(calendarWith({10: 4, 20: 6}));

      // Three dots on each day, and the rest as a count.
      expect(find.byType(MarkerDot), findsNWidgets(6));
      expect(find.text('+1'), findsOneWidget);
      expect(find.text('+3'), findsOneWidget);
    });

    testWidgets('tells a screen reader the total, not how many are extra',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(calendarWith({10: 4, 20: 6}));

      // The dots are not read, so "+1" must not say "1 more events".
      expect(find.bySemanticsLabel(RegExp(r'\b4 events\b')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'\b6 events\b')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('more events')), findsNothing);

      // It is read together with the day number, as "10" then "4 events".
      final label = tester
          .getSemantics(find.bySemanticsLabel(RegExp(r'\b4 events\b')))
          .label;
      expect(label, contains('10'));
      expect(label, contains('4 events'));

      semantics.dispose();
    });

    testWidgets('shows no count when every event has a dot', (tester) async {
      await tester.pumpWidget(calendarWith({5: 1, 10: 3}));

      expect(find.byType(MarkerDot), findsNWidgets(4));
      expect(find.textContaining('+'), findsNothing);
    });

    testWidgets('keeps the markers the same height with a count',
        (tester) async {
      await tester.pumpWidget(calendarWith({10: 3, 20: 6}));

      final heights = {
        for (final box in tester.widgetList(find.byType(EventMarkers)))
          tester.getSize(find.byWidget(box)).height,
      };
      expect(heights, {MarkerDot.size});
    });

    testWidgets('does not overflow in a narrow window', (tester) async {
      tester.view.physicalSize = const Size(210, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(calendarWith({10: 12}));

      expect(find.text('+9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('tapping a day selects it and reports its events',
      (tester) async {
    DateTime? tappedDay;
    List<MarkdayEvent>? tappedEvents;

    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
          MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 11)),
        ],
        onDaySelected: (day, events) {
          tappedDay = day;
          tappedEvents = events;
        },
      )),
    );

    await tester.tap(find.text('10'));
    await tester.pump();

    expect(tappedDay, DateTime(2026, 12, 10));
    expect(tappedEvents!.map((e) => e.title), ['OA']);
  });

  testWidgets('tapping a day outside the month opens that month',
      (tester) async {
    var callCount = 0;
    DateTime? tappedDay;
    List<MarkdayEvent>? tappedEvents;

    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'New Year', date: DateTime(2027, 1, 1)),
        ],
        onDaySelected: (day, events) {
          callCount++;
          tappedDay = day;
          tappedEvents = events;
        },
      )),
    );

    // December 2026 grid has 1 Dec (first) and trailing 1 Jan 2027 (last).
    await tester.tap(find.text('1').last);
    // The months slide, so wait until only the new one shows.
    await tester.pumpAndSettle();

    expect(find.text('January 2027'), findsOneWidget);
    expect(callCount, 1);
    expect(tappedDay, DateTime(2027, 1, 1));
    expect(tappedEvents!.map((e) => e.title), ['New Year']);

    final cell = tester.widget<DayCell>(
      find.ancestor(of: find.text('1'), matching: find.byType(DayCell)),
    );
    expect(cell.isSelected, isTrue);
    expect(cell.isOutsideMonth, isFalse);
  });

  testWidgets('shows events at 9 AM on the last day of the grid',
      (tester) async {
    List<MarkdayEvent>? tappedEvents;
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        // The grid ends on Sunday 3 January.
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'One-off', date: DateTime(2027, 1, 3, 9)),
          MarkdayEvent(
            title: 'Weekly',
            date: DateTime(2026, 12, 27, 9),
            recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
          ),
        ],
        onDaySelected: (day, events) => tappedEvents = events,
      )),
    );

    // One on 27 December and two on 3 January.
    expect(find.byType(MarkerDot), findsNWidgets(3));
    await tester.tap(find.text('3').last);
    expect(tappedEvents!.map((e) => e.title), ['One-off', 'Weekly']);
  });

  testWidgets('marks a recurring event in each month', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2027, 1),
        events: [
          MarkdayEvent(
            title: 'Test',
            date: DateTime(2027, 1, 15, 9),
            recurrence: MarkdayRecurrence(
              frequency: MarkdayFrequency.monthly,
              monthDays: {15, 20},
              count: 3,
            ),
          ),
        ],
      )),
    );
    expect(find.byType(MarkerDot), findsNWidgets(2));

    await tester.tap(find.byTooltip('Next month'));
    // The months slide, so wait until only the new one shows.
    await tester.pumpAndSettle();
    expect(find.byType(MarkerDot), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkerDot), findsNothing);
  });

  testWidgets('reports the original event for a later occurrence',
      (tester) async {
    final event = _CompanyEvent(
      company: 'Acme Corp',
      title: 'Class test',
      date: DateTime(2026, 11, 5, 9),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    DateTime? tappedDay;
    List<MarkdayEvent>? tappedEvents;
    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [event],
        onDaySelected: (day, events) {
          tappedDay = day;
          tappedEvents = events;
        },
      )),
    );

    await tester.tap(find.text('10'));

    expect(tappedDay, DateTime(2026, 12, 10));
    expect(tappedEvents!.single, same(event));
  });

  testWidgets('shows an event added to the same list', (tester) async {
    final events = <MarkdayEvent>[];
    late StateSetter setState;
    await tester.pumpWidget(
      wrap(StatefulBuilder(builder: (context, setter) {
        setState = setter;
        return MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: events,
        );
      })),
    );
    expect(find.byType(MarkerDot), findsNothing);

    setState(
      () => events.add(
        MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
      ),
    );
    await tester.pump();

    expect(find.byType(MarkerDot), findsOneWidget);
  });

  group('initialSelectedDay', () {
    // December 2026 starts on a Tuesday, so its grid runs from Monday
    // 30 November to Sunday 3 January. Sundays fall on 6, 13, 20 and 27.
    List<DateTime> selectedDays(WidgetTester tester) => tester
        .widgetList<DayCell>(find.byType(DayCell))
        .where((cell) => cell.isSelected)
        .map((cell) => cell.day)
        .toList();

    testWidgets('selects the day on the first frame', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          initialSelectedDay: DateTime(2026, 12, 10),
        )),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('does not call onDaySelected for it', (tester) async {
      var calls = 0;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 10),
          onDaySelected: (day, events) => calls++,
        )),
      );
      await tester.pump();

      expect(calls, 0);
      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('opens on the month of the day when initialMonth is null',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialSelectedDay: DateTime(2027, 3, 15))),
      );

      expect(find.text('March 2027'), findsOneWidget);
      expect(selectedDays(tester), [DateTime(2027, 3, 15)]);
    });

    testWidgets('keeps initialMonth and shows the day once its month is open',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          initialSelectedDay: DateTime(2027, 2, 14),
        )),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDays(tester), isEmpty);

      await tester.tap(find.byTooltip('Next month'));
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();

      expect(find.text('February 2027'), findsOneWidget);
      expect(selectedDays(tester), [DateTime(2027, 2, 14)]);
    });

    group('in range mode', () {
      testWidgets('does not select the day', (tester) async {
        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialMonth: DateTime(2026, 12),
            initialSelectedDay: DateTime(2026, 12, 10),
            selectionMode: MarkdaySelectionMode.range,
          )),
        );

        expect(selectedDays(tester), isEmpty);
      });

      testWidgets('still opens on the month of the day', (tester) async {
        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialSelectedDay: DateTime(2027, 3, 15),
            selectionMode: MarkdaySelectionMode.range,
          )),
        );

        expect(find.text('March 2027'), findsOneWidget);
        expect(selectedDays(tester), isEmpty);
      });

      testWidgets('keeps initialMonth when both are set', (tester) async {
        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialMonth: DateTime(2026, 12),
            initialSelectedDay: DateTime(2027, 3, 15),
            selectionMode: MarkdaySelectionMode.range,
          )),
        );

        expect(find.text('December 2026'), findsOneWidget);
      });

      testWidgets('does not call onRangeSelected or onDaySelected',
          (tester) async {
        var calls = 0;

        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialSelectedDay: DateTime(2026, 12, 10),
            selectionMode: MarkdaySelectionMode.range,
            onRangeSelected: (start, end) => calls++,
            onDaySelected: (day, events) => calls++,
          )),
        );
        await tester.pump();

        expect(calls, 0);
      });

      testWidgets('the first tap starts a range of its own', (tester) async {
        final reports = <(DateTime, DateTime?)>[];

        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialSelectedDay: DateTime(2026, 12, 10),
            selectionMode: MarkdaySelectionMode.range,
            onRangeSelected: (start, end) => reports.add((start, end)),
          )),
        );

        await tester.tap(find.text('15'));
        await tester.pump();

        expect(reports, [(DateTime(2026, 12, 15), null)]);
        expect(selectedDays(tester), [DateTime(2026, 12, 15)]);
      });

      testWidgets('single mode still selects it', (tester) async {
        await tester.pumpWidget(
          wrap(MarkdayCalendar(
            initialSelectedDay: DateTime(2026, 12, 10),
          )),
        );

        expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
      });
    });

    testWidgets('ignores the time of day', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 10, 23, 59),
        )),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('selects a day from the neighbouring month in the grid',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          initialSelectedDay: DateTime(2026, 12, 31),
        )),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDays(tester), [DateTime(2026, 12, 31)]);
    });

    testWidgets('moves to a day the user taps, and reports only that tap',
        (tester) async {
      DateTime? tapped;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 10),
          onDaySelected: (day, events) => tapped = day,
        )),
      );

      await tester.tap(find.text('11'));
      await tester.pump();

      expect(tapped, DateTime(2026, 12, 11));
      expect(selectedDays(tester), [DateTime(2026, 12, 11)]);
    });

    testWidgets('does not select a day that isDayEnabled rejects',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 13),
          isDayEnabled: (day) => day.weekday != DateTime.sunday,
        )),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDays(tester), isEmpty);
    });

    testWidgets('selects a day that isDayEnabled accepts', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 14),
          isDayEnabled: (day) => day.weekday != DateTime.sunday,
        )),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 14)]);
    });

    testWidgets('does not select a day before firstMonth', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 10, 10),
          firstMonth: DateTime(2026, 12),
        )),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDays(tester), isEmpty);
    });

    testWidgets('does not select a day after lastMonth', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2027, 5, 10),
          lastMonth: DateTime(2026, 12),
        )),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(selectedDays(tester), isEmpty);
    });

    testWidgets('selects a day inside firstMonth and lastMonth',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialSelectedDay: DateTime(2026, 12, 10),
          firstMonth: DateTime(2026, 11),
          lastMonth: DateTime(2027, 1),
        )),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('is ignored when a controller is given', (tester) async {
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          controller: controller,
          initialSelectedDay: DateTime(2026, 12, 10),
        )),
      );

      expect(selectedDays(tester), isEmpty);
      expect(controller.selectedDay, isNull);
    });

    testWidgets('uses the controller\'s own initialSelectedDay',
        (tester) async {
      final controller = MarkdayController(
        initialSelectedDay: DateTime(2026, 12, 10),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          controller: controller,
          initialSelectedDay: DateTime(2026, 12, 20),
        )),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('does nothing when the value changes later', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialSelectedDay: DateTime(2026, 12, 10))),
      );
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialSelectedDay: DateTime(2026, 12, 20))),
      );

      expect(selectedDays(tester), [DateTime(2026, 12, 10)]);
    });

    testWidgets('selects nothing when it is null', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
      );

      expect(selectedDays(tester), isEmpty);
    });
  });

  group('isDayEnabled', () {
    // December 2026 starts on a Tuesday, so its grid runs from Monday
    // 30 November to Sunday 3 January. Sundays fall on 6, 13, 20 and 27.
    bool noSundays(DateTime day) => day.weekday != DateTime.sunday;

    Color? colorOf(WidgetTester tester, Finder day) =>
        tester.widget<Text>(day).style?.color;

    Finder selectedDays(WidgetTester tester) {
      final onPrimary = Theme.of(
        tester.element(find.byType(MarkdayCalendar)),
      ).colorScheme.onPrimary;
      return find.byWidgetPredicate(
        (w) => w is Text && w.style?.color == onPrimary,
      );
    }

    testWidgets('does not select or report a disabled day', (tester) async {
      final tapped = <DateTime>[];

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          onDaySelected: (day, events) => tapped.add(day),
        )),
      );

      await tester.tap(find.text('13'));
      await tester.pump();
      expect(tapped, isEmpty);
      expect(selectedDays(tester), findsNothing);

      await tester.tap(find.text('10'));
      await tester.pump();
      expect(tapped, [DateTime(2026, 12, 10)]);
      expect(selectedDays(tester), findsOneWidget);
    });

    testWidgets('does not select a disabled day outside the month',
        (tester) async {
      DateTime? tapped;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: (day) => day.month == 12,
          onDaySelected: (day, events) => tapped = day,
        )),
      );

      // The first '30' is Monday 30 November, shown before the 1st.
      await tester.tap(find.text('30').first);
      await tester.pump();

      expect(tapped, isNull);
      expect(find.text('December 2026'), findsOneWidget);
    });

    testWidgets('lets every day be selected when it is null', (tester) async {
      final tapped = <DateTime>[];

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          onDaySelected: (day, events) => tapped.add(day),
        )),
      );

      await tester.tap(find.text('13'));
      await tester.pump();

      expect(tapped, [DateTime(2026, 12, 13)]);
    });

    testWidgets('keeps the dots on a disabled day', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          events: [
            MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 13, 9)),
            MarkdayEvent(title: 'Test', date: DateTime(2026, 12, 13, 14)),
          ],
        )),
      );

      expect(find.byType(MarkerDot), findsNWidgets(2));
    });

    testWidgets('keeps a recurring event on a disabled day', (tester) async {
      final event = MarkdayEvent(
        title: 'Coding round',
        date: DateTime(2026, 12, 5, 9),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.saturday, DateTime.sunday},
          count: 4,
        ),
      );
      final tapped = <DateTime>[];
      List<MarkdayEvent>? tappedEvents;

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
          events: [event],
          onDaySelected: (day, events) {
            tapped.add(day);
            tappedEvents = events;
          },
        )),
      );

      // On 5, 6, 12 and 13 December: the disabled Sundays keep their dots and
      // their place in the count, so there is nothing on the 19th.
      Finder dotsOn(String day) => find.descendant(
            of: find.widgetWithText(DayCell, day),
            matching: find.byType(MarkerDot),
          );
      for (final day in ['12', '13']) {
        expect(dotsOn(day), findsOneWidget);
      }
      expect(dotsOn('19'), findsNothing);
      expect(find.byType(MarkerDot), findsNWidgets(4));

      await tester.tap(find.text('13'));
      await tester.pump();
      expect(tapped, isEmpty);
      expect(selectedDays(tester), findsNothing);

      await tester.tap(find.text('12'));
      await tester.pump();
      expect(tapped, [DateTime(2026, 12, 12)]);
      expect(tappedEvents!.single, same(event));
    });

    testWidgets('fades a disabled day apart from enabled and outside days',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: noSundays,
        )),
      );

      final enabled = colorOf(tester, find.text('10'));
      final disabled = colorOf(tester, find.text('13'));
      final outside = colorOf(tester, find.text('30').first);

      expect(disabled, isNot(enabled));
      expect(disabled, isNot(outside));
    });

    testWidgets('clears a selected day that becomes disabled for good',
        (tester) async {
      Widget calendar(bool Function(DateTime) isDayEnabled) => wrap(
            MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              isDayEnabled: isDayEnabled,
            ),
          );

      await tester.pumpWidget(calendar((_) => true));
      await tester.tap(find.text('10'));
      await tester.pump();
      expect(selectedDays(tester), findsOneWidget);

      await tester.pumpWidget(calendar((day) => day.day != 10));
      expect(selectedDays(tester), findsNothing);

      // Enabling it again does not bring the selection back.
      await tester.pumpWidget(calendar((_) => true));
      expect(selectedDays(tester), findsNothing);
    });

    testWidgets('keeps the selection while its day stays enabled',
        (tester) async {
      Widget calendar(bool Function(DateTime) isDayEnabled) => wrap(
            MarkdayCalendar(
              initialMonth: DateTime(2026, 12),
              isDayEnabled: isDayEnabled,
            ),
          );

      await tester.pumpWidget(calendar((_) => true));
      await tester.tap(find.text('10'));
      await tester.pump();

      await tester.pumpWidget(calendar(noSundays));
      expect(selectedDays(tester), findsOneWidget);
    });

    testWidgets('still marks today when today is disabled', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(isDayEnabled: (_) => false)),
      );

      // Today is the only day drawn with a border.
      final todayRing = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).border != null,
      );
      expect(todayRing, findsOneWidget);
    });

    testWidgets('still changes months when every day is disabled',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          isDayEnabled: (_) => false,
        )),
      );

      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();

      expect(find.text('January 2027'), findsOneWidget);
    });
  });

  testWidgets('colours weekend numbers and labels, unless turned off',
      (tester) async {
    Color? colorOf(Finder finder) => tester.widget<Text>(finder).style?.color;

    await tester.pumpWidget(
      wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
    );
    final colors = Theme.of(tester.element(find.text('12'))).colorScheme;

    // 12 December is a Saturday, 13 a Sunday, 11 a Friday.
    expect(colorOf(find.text('12')), colors.error);
    expect(colorOf(find.text('13')), colors.error);
    expect(colorOf(find.text('11')), colors.onSurface);
    // Both S labels.
    for (final label in tester.widgetList<Text>(find.text('S'))) {
      expect(label.style?.color, colors.error);
    }
    // 3 January, a Sunday from the next month, stays faded.
    expect(colorOf(find.text('3').last), colors.outline);

    // A selected weekend day keeps the readable selected style.
    await tester.tap(find.text('12'));
    await tester.pump();
    expect(colorOf(find.text('12')), colors.onPrimary);

    await tester.pumpWidget(
      wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        highlightWeekends: false,
      )),
    );
    expect(colorOf(find.text('13')), colors.onSurface);
  });

  group('multi-day event bars', () {
    testWidgets('shows multi-day event as a bar and keeps dots for single-day',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Hiring drive',
              date: DateTime(2026, 12, 8, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.teal,
            ),
            MarkdayEvent(
              title: 'OA',
              date: DateTime(2026, 12, 9, 14),
            ),
          ],
        )),
      );

      expect(find.byType(EventBar), findsOneWidget);
      expect(find.text('Hiring drive'), findsOneWidget);
      expect(find.byType(MarkerDot), findsOneWidget);
    });

    testWidgets('wraps bars across weeks and spans faded outside-month days',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Week crosser',
              date: DateTime(2026, 12, 11, 9),
              end: DateTime(2026, 12, 15, 18),
            ),
            MarkdayEvent(
              title: 'Month crosser',
              date: DateTime(2026, 12, 30, 9),
              end: DateTime(2027, 1, 2, 18),
            ),
          ],
        )),
      );

      final weekSegments = tester
          .widgetList<EventBar>(find.byType(EventBar))
          .where((b) => b.segment.event.title == 'Week crosser')
          .toList();
      expect(weekSegments.length, 2);
      expect(weekSegments[0].segment.continuesFromPrevious, isFalse);
      expect(weekSegments[0].segment.continuesToNext, isTrue);
      expect(weekSegments[1].segment.continuesFromPrevious, isTrue);
      expect(weekSegments[1].segment.continuesToNext, isFalse);

      final monthSegment = tester
          .widgetList<EventBar>(find.byType(EventBar))
          .singleWhere((b) => b.segment.event.title == 'Month crosser');
      expect(monthSegment.segment.startCol, 2);
      expect(monthSegment.segment.endCol, 5);
    });

    testWidgets(
        'keeps three overlapping bars on separate lines without jumping',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Drive A',
              date: DateTime(2026, 12, 7, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.indigo,
            ),
            MarkdayEvent(
              title: 'Drive B',
              date: DateTime(2026, 12, 7, 10),
              end: DateTime(2026, 12, 8, 18),
              color: Colors.orange,
            ),
            MarkdayEvent(
              title: 'Drive C',
              date: DateTime(2026, 12, 8, 11),
              end: DateTime(2026, 12, 11, 18),
              color: Colors.green,
            ),
          ],
        )),
      );

      final rectA = tester.getRect(find.widgetWithText(EventBar, 'Drive A'));
      final rectB = tester.getRect(find.widgetWithText(EventBar, 'Drive B'));
      final rectC = tester.getRect(find.widgetWithText(EventBar, 'Drive C'));

      expect(rectA.bottom, lessThanOrEqualTo(rectB.top));
      expect(rectB.bottom, lessThanOrEqualTo(rectC.top));
      expect(rectA.height, rectB.height);
      expect(rectB.height, rectC.height);
    });

    testWidgets('caps visible lines at 3 and shows overflow count',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            for (var i = 0; i < 5; i++)
              MarkdayEvent(
                title: 'Event $i',
                date: DateTime(2026, 12, 7, 9),
                end: DateTime(2026, 12, 9, 18),
              ),
          ],
        )),
      );

      expect(find.byType(EventBar), findsNWidgets(3));
      expect(find.text('+2'), findsNWidgets(3));
    });

    testWidgets('onDaySelected reports multi-day event on every covered day',
        (tester) async {
      final tapped = <DateTime, List<String>>{};
      final drive = MarkdayEvent(
        title: 'Hiring drive',
        date: DateTime(2026, 12, 30, 9),
        end: DateTime(2027, 1, 2, 18),
      );

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [drive],
          onDaySelected: (day, events) =>
              tapped[day] = events.map((e) => e.title).toList(),
        )),
      );

      await tester.tap(find.text('30').last);
      await tester.tap(find.text('31'));
      await tester.tap(find.text('1').last);
      // Tapping a day of January opens it, so wait for the slide to end.
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.tap(find.text('3').last);

      expect(tapped, {
        DateTime(2026, 12, 30): ['Hiring drive'],
        DateTime(2026, 12, 31): ['Hiring drive'],
        DateTime(2027, 1, 1): ['Hiring drive'],
        DateTime(2027, 1, 2): ['Hiring drive'],
        DateTime(2027, 1, 3): <String>[],
      });
    });

    testWidgets('treats exact midnight end and end before start correctly',
        (tester) async {
      final tapped = <DateTime, List<String>>{};
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Until midnight',
              date: DateTime(2026, 12, 10, 9),
              end: DateTime(2026, 12, 11, 0, 0),
            ),
            MarkdayEvent(
              title: 'Invalid end',
              date: DateTime(2026, 12, 15, 10),
              end: DateTime(2026, 12, 13, 10),
            ),
          ],
          onDaySelected: (day, events) =>
              tapped[day] = events.map((e) => e.title).toList(),
        )),
      );

      expect(find.byType(EventBar), findsNothing);
      expect(find.byType(MarkerDot), findsNWidgets(2));

      await tester.tap(find.text('10'));
      await tester.tap(find.text('11'));
      await tester.tap(find.text('13'));
      await tester.tap(find.text('15'));

      expect(tapped[DateTime(2026, 12, 10)], ['Until midnight']);
      expect(tapped[DateTime(2026, 12, 11)], isEmpty);
      expect(tapped[DateTime(2026, 12, 13)], isEmpty);
      expect(tapped[DateTime(2026, 12, 15)], ['Invalid end']);
    });

    testWidgets(
        'lays out cleanly at phone width with week, month and overlapping bars',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          events: [
            MarkdayEvent(
              title: 'Hiring drive',
              date: DateTime(2026, 12, 11, 9),
              end: DateTime(2026, 12, 15, 18),
              color: Colors.teal,
            ),
            MarkdayEvent(
              title: 'Winter camp',
              date: DateTime(2026, 12, 30, 9),
              end: DateTime(2027, 1, 2, 18),
              color: Colors.indigo,
            ),
            MarkdayEvent(
              title: 'Sprint A',
              date: DateTime(2026, 12, 7, 9),
              end: DateTime(2026, 12, 10, 18),
              color: Colors.orange,
            ),
            MarkdayEvent(
              title: 'Sprint B',
              date: DateTime(2026, 12, 7, 10),
              end: DateTime(2026, 12, 9, 18),
              color: Colors.green,
            ),
            MarkdayEvent(
              title: 'Sprint C',
              date: DateTime(2026, 12, 8, 11),
              end: DateTime(2026, 12, 11, 18),
              color: Colors.red,
            ),
          ],
        )),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(EventBar), findsNWidgets(6));
    });
  });

  group('firstMonth and lastMonth', () {
    // The tooltip is 'Next month' or 'Previous month'.
    bool enabled(WidgetTester tester, String direction) =>
        tester
            .widget<IconButton>(find.ancestor(
              of: find.byTooltip('$direction month'),
              matching: find.byType(IconButton),
            ))
            .onPressed !=
        null;

    Widget limited({DateTime? initialMonth}) => wrap(MarkdayCalendar(
          initialMonth: initialMonth ?? DateTime(2026, 12),
          firstMonth: DateTime(2026, 11, 20),
          lastMonth: DateTime(2027, 1, 5),
        ));

    testWidgets('stops at the first and last month', (tester) async {
      await tester.pumpWidget(limited());

      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('January 2027'), findsOneWidget);
      expect(enabled(tester, 'Next'), isFalse);

      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('January 2027'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('November 2026'), findsOneWidget);
      expect(enabled(tester, 'Previous'), isFalse);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('November 2026'), findsOneWidget);
    });

    testWidgets('keeps both arrows enabled inside the range', (tester) async {
      await tester.pumpWidget(limited());

      expect(enabled(tester, 'Previous'), isTrue);
      expect(enabled(tester, 'Next'), isTrue);
    });

    testWidgets('has no limit when both are null', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
      );

      expect(enabled(tester, 'Previous'), isTrue);
      expect(enabled(tester, 'Next'), isTrue);
    });

    testWidgets('works with only firstMonth', (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        firstMonth: DateTime(2026, 12),
      )));

      expect(enabled(tester, 'Previous'), isFalse);
      expect(enabled(tester, 'Next'), isTrue);
      await tester.tap(find.byTooltip('Next month'));
      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('February 2027'), findsOneWidget);
    });

    testWidgets('works with only lastMonth', (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        lastMonth: DateTime(2026, 12),
      )));

      expect(enabled(tester, 'Next'), isFalse);
      expect(enabled(tester, 'Previous'), isTrue);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('October 2026'), findsOneWidget);
    });

    testWidgets('starts inside the range when initialMonth is outside it',
        (tester) async {
      await tester.pumpWidget(limited(initialMonth: DateTime(2020, 5)));
      expect(find.text('November 2026'), findsOneWidget);

      await tester.pumpWidget(wrap(const SizedBox()));
      await tester.pumpWidget(limited(initialMonth: DateTime(2030, 5)));
      expect(find.text('January 2027'), findsOneWidget);
    });

    testWidgets('disables both arrows when the limits are one month',
        (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        firstMonth: DateTime(2026, 12, 25),
        lastMonth: DateTime(2026, 12, 1),
      )));

      expect(find.text('December 2026'), findsOneWidget);
      expect(enabled(tester, 'Previous'), isFalse);
      expect(enabled(tester, 'Next'), isFalse);
    });

    testWidgets('moves back inside limits that change', (tester) async {
      await tester.pumpWidget(limited());
      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('January 2027'), findsOneWidget);

      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        firstMonth: DateTime(2026, 11),
        lastMonth: DateTime(2026, 12),
      )));

      expect(find.text('December 2026'), findsOneWidget);
      expect(enabled(tester, 'Previous'), isTrue);
      expect(enabled(tester, 'Next'), isFalse);
    });

    testWidgets('allows moves across a year end and a leap day',
        (tester) async {
      await tester.pumpWidget(wrap(MarkdayCalendar(
        initialMonth: DateTime(2028, 1, 31),
        firstMonth: DateTime(2027, 12, 31),
        lastMonth: DateTime(2028, 2, 29),
      )));

      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('February 2028'), findsOneWidget);
      expect(enabled(tester, 'Next'), isFalse);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('December 2027'), findsOneWidget);
      expect(enabled(tester, 'Previous'), isFalse);
    });

    group('days shown from months outside the range', () {
      // November 2026 starts on a Sunday, so its grid runs from Monday
      // 26 October to Sunday 6 December.
      testWidgets('can not be selected or reported before firstMonth',
          (tester) async {
        final controller = MarkdayController(initialMonth: DateTime(2026, 11));
        addTearDown(controller.dispose);
        final tapped = <DateTime>[];
        await tester.pumpWidget(wrap(MarkdayCalendar(
          controller: controller,
          firstMonth: DateTime(2026, 11),
          onDaySelected: (day, events) => tapped.add(day),
        )));

        // The first '28' is Wednesday 28 October, shown before the 1st.
        await tester.tap(find.text('28').first);
        await tester.pump();

        expect(tapped, isEmpty);
        expect(controller.selectedDay, isNull);
        expect(find.text('November 2026'), findsOneWidget);
      });

      testWidgets('can not be selected or reported after lastMonth',
          (tester) async {
        final controller = MarkdayController(initialMonth: DateTime(2026, 11));
        addTearDown(controller.dispose);
        final tapped = <DateTime>[];
        await tester.pumpWidget(wrap(MarkdayCalendar(
          controller: controller,
          lastMonth: DateTime(2026, 11),
          onDaySelected: (day, events) => tapped.add(day),
        )));

        // The last '2' is Wednesday 2 December, shown after the 30th.
        await tester.tap(find.text('2').last);
        await tester.pump();

        expect(tapped, isEmpty);
        expect(controller.selectedDay, isNull);
        expect(find.text('November 2026'), findsOneWidget);
      });

      testWidgets('can still be selected when their month is inside the range',
          (tester) async {
        final tapped = <DateTime>[];
        await tester.pumpWidget(wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          firstMonth: DateTime(2026, 11),
          onDaySelected: (day, events) => tapped.add(day),
        )));

        // The first '30' is Monday 30 November, shown before 1 December.
        await tester.tap(find.text('30').first);
        await tester.pump();

        expect(tapped, [DateTime(2026, 11, 30)]);
        expect(find.text('November 2026'), findsOneWidget);
      });
    });

    group('with a controller', () {
      late MarkdayController controller;

      setUp(() {
        controller = MarkdayController(initialMonth: DateTime(2026, 12));
      });

      tearDown(() => controller.dispose());

      Widget controlled() => wrap(MarkdayCalendar(
            controller: controller,
            firstMonth: DateTime(2026, 11),
            lastMonth: DateTime(2027, 1),
          ));

      testWidgets('showMonth after the last month stops at the last month',
          (tester) async {
        await tester.pumpWidget(controlled());

        controller.showMonth(DateTime(2027, 6));
        // The controller never holds a month outside the range.
        expect(controller.month, DateTime(2027, 1));
        // One frame is enough: June is never drawn.
        await tester.pump();

        expect(find.text('June 2027'), findsNothing);
        expect(find.text('January 2027'), findsOneWidget);
        expect(enabled(tester, 'Next'), isFalse);
        expect(enabled(tester, 'Previous'), isTrue);
      });

      testWidgets('showMonth before the first month stops at the first month',
          (tester) async {
        await tester.pumpWidget(controlled());

        controller.showMonth(DateTime(2020));
        expect(controller.month, DateTime(2026, 11));
        await tester.pump();

        expect(find.text('November 2026'), findsOneWidget);
        expect(enabled(tester, 'Previous'), isFalse);
        expect(enabled(tester, 'Next'), isTrue);
      });

      testWidgets('nextMonth and previousMonth stay inside the range',
          (tester) async {
        await tester.pumpWidget(controlled());

        controller.nextMonth();
        controller.nextMonth();
        controller.nextMonth();
        expect(controller.month, DateTime(2027, 1));

        controller.previousMonth();
        controller.previousMonth();
        controller.previousMonth();
        controller.previousMonth();
        expect(controller.month, DateTime(2026, 11));
      });

      testWidgets('does not tell listeners about a month outside the range',
          (tester) async {
        await tester.pumpWidget(controlled());
        final months = <DateTime>[];
        controller.addListener(() => months.add(controller.month));

        controller.showMonth(DateTime(2027, 6));
        controller.showMonth(DateTime(2027, 7));

        expect(months, [DateTime(2027, 1)]);
      });

      testWidgets('moves a controller that starts outside the range',
          (tester) async {
        controller.dispose();
        controller = MarkdayController(initialMonth: DateTime(2030, 5));
        var notified = 0;
        controller.addListener(() => notified++);

        await tester.pumpWidget(controlled());

        // Already inside the range in the first frame.
        expect(find.text('January 2027'), findsOneWidget);
        expect(controller.month, DateTime(2027, 1));
        expect(enabled(tester, 'Next'), isFalse);
        expect(enabled(tester, 'Previous'), isTrue);
        // Listeners are told once the frame is done.
        expect(notified, 1);
      });

      testWidgets('moves the controller when the limits change',
          (tester) async {
        await tester.pumpWidget(controlled());
        controller.showMonth(DateTime(2027, 1));
        await tester.pump();

        await tester.pumpWidget(wrap(MarkdayCalendar(
          controller: controller,
          firstMonth: DateTime(2026, 11),
          lastMonth: DateTime(2026, 12),
        )));

        expect(find.text('December 2026'), findsOneWidget);
        expect(controller.month, DateTime(2026, 12));
        expect(enabled(tester, 'Next'), isFalse);
        expect(enabled(tester, 'Previous'), isTrue);
      });

      testWidgets('selectDay ignores a day outside the range', (tester) async {
        await tester.pumpWidget(controlled());

        controller.selectDay(DateTime(2027, 6, 10));
        expect(controller.selectedDay, isNull);
        expect(controller.month, DateTime(2026, 12));

        controller.selectDay(DateTime(2027, 1, 10));
        expect(controller.selectedDay, DateTime(2027, 1, 10));
        expect(controller.month, DateTime(2027, 1));
      });

      testWidgets('is not limited once the calendar is gone', (tester) async {
        await tester.pumpWidget(controlled());
        await tester.pumpWidget(wrap(const SizedBox()));

        controller.showMonth(DateTime(2030, 3));

        expect(controller.month, DateTime(2030, 3));
      });
    });
  });

  group('firstDayOfWeek', () {
    final labels = find.byWidgetPredicate(
      (w) => w is Text && RegExp(r'^[A-Z]$').hasMatch(w.data ?? ''),
    );

    Future<void> pumpStartingOn(WidgetTester tester, int day) {
      return tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          firstDayOfWeek: day,
        )),
      );
    }

    List<String?> labelLetters(WidgetTester tester) =>
        [for (final label in tester.widgetList<Text>(labels)) label.data];

    testWidgets('starts on Monday by default', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(initialMonth: DateTime(2026, 12))),
      );

      expect(labelLetters(tester), ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
      expect(
        tester.widgetList<DayCell>(find.byType(DayCell)).first.day,
        DateTime(2026, 11, 30),
      );
    });

    testWidgets('lines up the labels and the days for a Sunday start',
        (tester) async {
      await pumpStartingOn(tester, DateTime.sunday);

      expect(labelLetters(tester), ['S', 'M', 'T', 'W', 'T', 'F', 'S']);
      expect(
        tester.widgetList<DayCell>(find.byType(DayCell)).first.day,
        DateTime(2026, 11, 29),
      );
    });

    testWidgets('lines up the labels and the days for a Saturday start',
        (tester) async {
      await pumpStartingOn(tester, DateTime.saturday);

      expect(labelLetters(tester), ['S', 'S', 'M', 'T', 'W', 'T', 'F']);
      expect(
        tester.widgetList<DayCell>(find.byType(DayCell)).first.day,
        DateTime(2026, 11, 28),
      );
    });

    testWidgets('colours the weekend labels wherever they fall',
        (tester) async {
      await pumpStartingOn(tester, DateTime.saturday);
      final error = Theme.of(tester.element(find.byType(MarkdayCalendar)))
          .colorScheme
          .error;

      // Saturday and Sunday come first: S, S, M, T, W, T, F.
      final colors = [
        for (final label in tester.widgetList<Text>(labels)) label.style?.color,
      ];
      expect(colors.take(2), everyElement(error));
      expect(colors.skip(2), everyElement(isNot(error)));
    });
    testWidgets('Today button returns to the current month', (tester) async {
      final controller = MarkdayController();
      await tester.pumpWidget(wrap(MarkdayCalendar(controller: controller)));

      final current = controller.month;
      final button = find.byKey(const Key('today_button'));
      bool enabled() => tester.widget<IconButton>(button).onPressed != null;

      expect(enabled(), isFalse);

      // Move three months ahead
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pump();
      }
      expect(enabled(), isTrue);

      await tester.tap(button);
      await tester.pump();
      expect(controller.month, current);
      expect(enabled(), isFalse);
    });
  });

  group('dimPastDays', () {
    // January 2020 is entirely in the past and January 2100 entirely in the
    // future, so these tests don't depend on today's date.
    Color? colorOf(WidgetTester tester, String day) =>
        tester.widget<Text>(find.text(day)).style?.color;

    List<Color> dotColors(WidgetTester tester) => [
          for (final dot in tester.widgetList<MarkerDot>(
            find.byType(MarkerDot),
          ))
            dot.color,
        ];

    ColorScheme colorsOf(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(MarkdayCalendar))).colorScheme;

    Future<void> pumpMonth(
      WidgetTester tester,
      DateTime month, {
      bool? dimPastDays,
      void Function(DateTime, List<MarkdayEvent>)? onDaySelected,
    }) {
      return tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: month,
          dimPastDays: dimPastDays ?? false,
          onDaySelected: onDaySelected,
          events: [
            MarkdayEvent(
              title: 'OA',
              date: DateTime(month.year, month.month, 15, 9),
            ),
          ],
        )),
      );
    }

    testWidgets('is off by default', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayCalendar(
          initialMonth: DateTime(2020, 1),
          events: [MarkdayEvent(title: 'OA', date: DateTime(2020, 1, 15, 9))],
        )),
      );

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface);
      expect(dotColors(tester), [colors.primary]);
    });

    testWidgets('fades past days and their dots when on', (tester) async {
      await pumpMonth(tester, DateTime(2020, 1), dimPastDays: true);

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface.withAlpha(97));
      expect(dotColors(tester), [colors.primary.withAlpha(97)]);
    });

    testWidgets('leaves later days alone when on', (tester) async {
      await pumpMonth(tester, DateTime(2100, 1), dimPastDays: true);

      final colors = colorsOf(tester);
      expect(colorOf(tester, '15'), colors.onSurface);
      expect(dotColors(tester), [colors.primary]);
    });

    testWidgets('still lets a faded past day be tapped', (tester) async {
      final tapped = <DateTime>[];

      await pumpMonth(
        tester,
        DateTime(2020, 1),
        dimPastDays: true,
        onDaySelected: (day, events) => tapped.add(day),
      );
      await tester.tap(find.text('15'));
      await tester.pump();

      expect(tapped, [DateTime(2020, 1, 15)]);
    });
  });
}

class _CompanyEvent extends MarkdayEvent {
  const _CompanyEvent({
    required this.company,
    required super.title,
    required super.date,
    super.recurrence,
  });

  final String company;
}
