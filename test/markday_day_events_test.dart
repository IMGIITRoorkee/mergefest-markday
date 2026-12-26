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

  testWidgets('a weekly bootcamp shows the dates of the week in view',
      (tester) async {
    final camp = MarkdayEvent(
      title: 'Bootcamp',
      date: DateTime(2026, 12, 14, 9),
      end: DateTime(2026, 12, 15, 17),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    await tester.pumpWidget(wrap(MarkdayDayEvents(
      day: DateTime(2026, 12, 22),
      events: [camp],
    )));
    expect(find.textContaining('Dec 21 – Dec 22'), findsOneWidget);
    expect(find.text('9:00 AM'), findsNothing);
  });

  testWidgets('a recurring midnight end excludes the following day',
      (tester) async {
    final camp = MarkdayEvent(
      title: 'Bootcamp',
      date: DateTime(2026, 12, 21, 9),
      end: DateTime(2026, 12, 23),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );
    await tester.pumpWidget(wrap(MarkdayDayEvents(
      day: DateTime(2027, 1, 5),
      events: [camp],
    )));
    expect(find.textContaining('Jan 4 – Jan 5'), findsOneWidget);
  });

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

  testWidgets('shows the recurrence sentence under a recurring event title',
      (tester) async {
    final recurring = MarkdayEvent(
      title: 'Weekly mock interview',
      date: DateTime(2026, 12, 7, 9),
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    );

    await tester.pumpWidget(
      wrap(MarkdayDayEvents(day: day, events: [recurring])),
    );

    expect(find.text('Weekly mock interview'), findsOneWidget);
    expect(find.text('Every Monday'), findsOneWidget);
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

  testWidgets('hides the link icon when onUrlTap is not provided',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: [
          MarkdayEvent(
            title: 'Linked assessment',
            date: DateTime(2026, 12, 10, 9),
            url: Uri.parse('https://example.com/assessment'),
          ),
        ],
      )),
    );

    expect(find.text('Linked assessment'), findsOneWidget);
    expect(find.byTooltip('Event link'), findsNothing);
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

  testWidgets('shows end time for a same-day event', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: [
          MarkdayEvent(
            title: 'OA',
            date: DateTime(2026, 12, 10, 9),
            end: DateTime(2026, 12, 10, 10, 30),
            description: '90 minutes',
          ),
        ],
      )),
    );

    expect(find.text('9:00 AM – 10:30 AM · 90 minutes'), findsOneWidget);
  });

  testWidgets('shows end date and time on the first day of a multi-day event',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: DateTime(2026, 12, 21),
        events: [
          MarkdayEvent(
            title: 'Hiring drive',
            date: DateTime(2026, 12, 21, 9),
            end: DateTime(2026, 12, 23, 17),
          ),
        ],
      )),
    );

    expect(find.text('9:00 AM – Dec 23, 5:00 PM'), findsOneWidget);
  });

  testWidgets('omits end time when end is not after start', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: day,
        events: [
          MarkdayEvent(
            title: 'Talk',
            date: DateTime(2026, 12, 10, 9),
            end: DateTime(2026, 12, 10, 9),
          ),
        ],
      )),
    );

    expect(find.text('9:00 AM'), findsOneWidget);
  });

  testWidgets('shows end time for a recurring same-day event', (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: DateTime(2026, 12, 17),
        events: [
          MarkdayEvent(
            title: 'Weekly lab',
            date: DateTime(2026, 12, 10, 14),
            end: DateTime(2026, 12, 10, 15, 30),
            recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
          ),
        ],
      )),
    );

    expect(find.text('2:00 PM – 3:30 PM'), findsOneWidget);
  });

  testWidgets('multi-day event ending at midnight stops on the previous day',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: DateTime(2026, 12, 21),
        events: [
          MarkdayEvent(
            title: 'Hiring drive',
            date: DateTime(2026, 12, 21, 9),
            end: DateTime(2026, 12, 24),
          ),
        ],
      )),
    );

    expect(find.text('9:00 AM – Dec 23'), findsOneWidget);
  });

  testWidgets('full-day midnight-to-midnight event shows its date',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: DateTime(2026, 12, 21),
        events: [
          MarkdayEvent(
            title: 'Holiday',
            date: DateTime(2026, 12, 21),
            end: DateTime(2026, 12, 22),
          ),
        ],
      )),
    );

    expect(find.text('Dec 21'), findsOneWidget);
    expect(find.text('12:00 AM – 12:00 AM'), findsNothing);
  });

  testWidgets('multi-day midnight-to-midnight event shows its covered dates',
      (tester) async {
    await tester.pumpWidget(
      wrap(MarkdayDayEvents(
        day: DateTime(2026, 12, 21),
        events: [
          MarkdayEvent(
            title: 'Fest',
            date: DateTime(2026, 12, 21),
            end: DateTime(2026, 12, 24),
          ),
        ],
      )),
    );

    expect(find.text('Dec 21 – Dec 23'), findsOneWidget);
  });
}
