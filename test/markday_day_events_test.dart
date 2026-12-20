import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  final day = DateTime(2026, 12, 10);
  final events = [
    MarkdayEvent(title: 'Interview', date: DateTime(2026, 12, 10, 14)),
    MarkdayEvent(
      title: 'OA',
      date: DateTime(2026, 12, 10, 9),
      color: Colors.indigo,
      description: '90 minutes',
    ),
  ];

  testWidgets('shows the date and a row per event, earliest first',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(day: day, events: events)),
    );

    expect(find.text('Thursday, December 10, 2026'), findsOneWidget);
    expect(find.text('9:00 AM · 90 minutes'), findsOneWidget);
    expect(find.text('2:00 PM'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('OA')).dy,
      lessThan(tester.getTopLeft(find.text('Interview')).dy),
    );
    expect(
      tester
          .widgetList<CircleAvatar>(find.byType(CircleAvatar))
          .map((avatar) => avatar.backgroundColor),
      [
        Colors.indigo,
        Theme.of(tester.element(find.text('OA'))).colorScheme.primary
      ],
    );
  });

  testWidgets('builds rows with eventBuilder, earliest first', (tester) async {
    final built = <String>[];

    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: events,
        eventBuilder: (context, event) {
          built.add(event.title);
          return Text('Row: ${event.title}');
        },
      )),
    );

    expect(built, ['OA', 'Interview']);
    expect(find.text('Row: OA'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('sorts by time of day, not by when a series started',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: [
          MarkdayEvent(
            title: 'Coding round',
            date: DateTime(2026, 11, 1, 20),
            recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.daily),
          ),
          MarkdayEvent(title: 'OA', date: DateTime(2026, 12, 10, 9)),
        ],
      )),
    );

    expect(
      tester.getTopLeft(find.text('OA')).dy,
      lessThan(tester.getTopLeft(find.text('Coding round')).dy),
    );
  });

  testWidgets('calls onUrlTap when a linked event row is tapped',
      (tester) async {
    Uri? tappedUrl;
    final url = Uri.parse('https://example.com/assessment');

    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: [
          MarkdayEvent(
            title: 'Linked assessment',
            date: DateTime(2026, 12, 10, 9),
            url: url,
          ),
        ],
        onUrlTap: (value) => tappedUrl = value,
      )),
    );

    expect(find.byTooltip('Event link'), findsOneWidget);
    await tester.tap(find.text('Linked assessment'));
    expect(tappedUrl, url);
  });

  testWidgets('shows the default empty state', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(day: day, events: const [])),
    );

    expect(find.text('Nothing on this day.'), findsOneWidget);
  });

  testWidgets('shows a custom empty state', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: const [],
        emptyState: const Text('Free day'),
      )),
    );

    expect(find.text('Free day'), findsOneWidget);
    expect(find.text('Nothing on this day.'), findsNothing);
  });
}
