import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/day_change.dart';
import 'package:markday/src/event_layout.dart';
import 'package:markday/src/event_loading.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/timeline_layout.dart';
import 'package:markday/src/week_layout.dart';
import 'package:markday/src/widgets/event_markers.dart';
import 'package:markday/src/widgets/week_blocks.dart';

Widget _wrap(Widget child, {ThemeData? theme, bool alwaysUse24Hour = false}) =>
    MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(alwaysUse24HourFormat: alwaysUse24Hour),
        child: Scaffold(body: child),
      ),
    );

String _unfold(String ics) => ics.replaceAll('\r\n ', '');

void main() {
  group('deadlineCountdown', () {
    test('handles boundaries just before and after midnight and due time', () {
      final due = DateTime(2026, 12, 22, 23, 59);
      const labels = MarkdayDeadlineLabels();

      expect(
        labels.formatCountdown(
          deadlineCountdown(due, now: DateTime(2026, 12, 20, 23, 59, 59)),
        ),
        '2 days left',
      );
      expect(
        labels.formatCountdown(
          deadlineCountdown(due, now: DateTime(2026, 12, 21, 0, 0, 0)),
        ),
        '1 day left',
      );
      expect(
        labels.formatCountdown(
          deadlineCountdown(due, now: DateTime(2026, 12, 21, 23, 59, 59)),
        ),
        '1 day left',
      );
      expect(
        labels.formatCountdown(
          deadlineCountdown(due, now: DateTime(2026, 12, 22, 0, 0, 0)),
        ),
        'Due today',
      );
      expect(
        labels.formatCountdown(
          deadlineCountdown(due, now: DateTime(2026, 12, 22, 23, 58, 59)),
        ),
        'Due today',
      );

      final atDue = deadlineCountdown(due, now: DateTime(2026, 12, 22, 23, 59));
      expect(atDue.isPassed, isTrue);
      expect(labels.formatCountdown(atDue), 'Closed');

      final afterDue =
          deadlineCountdown(due, now: DateTime(2026, 12, 22, 23, 59, 1));
      expect(afterDue.isPassed, isTrue);
      expect(labels.formatCountdown(afterDue), 'Closed');

      final nextDay = deadlineCountdown(due, now: DateTime(2026, 12, 23, 0, 0));
      expect(nextDay.isPassed, isTrue);
      expect(labels.formatCountdown(nextDay), 'Closed');
    });

    test('handles a deadline due exactly at midnight', () {
      final midnightDue = DateTime(2026, 12, 22, 0, 0);

      final oneSecondBefore = deadlineCountdown(
        midnightDue,
        now: DateTime(2026, 12, 21, 23, 59, 59),
      );
      expect(oneSecondBefore.status, MarkdayDeadlineStatus.upcoming);
      expect(oneSecondBefore.daysLeft, 1);

      final exactMidnight = deadlineCountdown(
        midnightDue,
        now: DateTime(2026, 12, 22, 0, 0, 0),
      );
      expect(exactMidnight.status, MarkdayDeadlineStatus.passed);

      final oneSecondAfter = deadlineCountdown(
        midnightDue,
        now: DateTime(2026, 12, 22, 0, 0, 1),
      );
      expect(oneSecondAfter.status, MarkdayDeadlineStatus.passed);
    });

    test('handles UTC pairs without local offset shift and year rollover', () {
      final dueUtc = DateTime.utc(2027, 1, 1, 0, 0);
      final beforeUtc = DateTime.utc(2026, 12, 31, 23, 59, 59);

      final countdown = deadlineCountdown(dueUtc, now: beforeUtc);
      expect(countdown.status, MarkdayDeadlineStatus.upcoming);
      expect(countdown.daysLeft, 1);

      final dueTodayUtc = deadlineCountdown(
        DateTime.utc(2027, 1, 1, 12, 0),
        now: DateTime.utc(2027, 1, 1, 0, 1),
      );
      expect(dueTodayUtc.status, MarkdayDeadlineStatus.dueToday);
    });

    test('handles mixed UTC due and local reference instant', () {
      final dueUtc = DateTime.utc(2026, 12, 22, 18, 29);
      final localDue = dueUtc.toLocal();

      final oneSecondBefore = deadlineCountdown(
        dueUtc,
        now: localDue.subtract(const Duration(seconds: 1)),
      );
      expect(oneSecondBefore.isPassed, isFalse);

      final atDue = deadlineCountdown(dueUtc, now: localDue);
      expect(atDue.isPassed, isTrue);

      final oneSecondAfter = deadlineCountdown(
        dueUtc,
        now: localDue.add(const Duration(seconds: 1)),
      );
      expect(oneSecondAfter.isPassed, isTrue);
    });

    test('supports translated custom MarkdayDeadlineLabels', () {
      final labels = MarkdayDeadlineLabels(
        dueLabel: (time) => 'Échéance $time',
        dueToday: "Échéance aujourd'hui",
        daysLeft: (days) =>
            days == 1 ? '1 jour restant' : '$days jours restants',
        closed: 'Clôturé',
      );

      expect(labels.dueLabel('23:59'), 'Échéance 23:59');
      expect(
        labels.formatCountdown(
          const MarkdayDeadlineCountdown(
            status: MarkdayDeadlineStatus.upcoming,
            daysLeft: 3,
          ),
        ),
        '3 jours restants',
      );
      expect(
        labels.formatCountdown(
          const MarkdayDeadlineCountdown(
            status: MarkdayDeadlineStatus.upcoming,
            daysLeft: 1,
          ),
        ),
        '1 jour restant',
      );
      expect(
        labels.formatCountdown(
          const MarkdayDeadlineCountdown(
            status: MarkdayDeadlineStatus.dueToday,
            daysLeft: 0,
          ),
        ),
        "Échéance aujourd'hui",
      );
      expect(
        labels.formatCountdown(
          const MarkdayDeadlineCountdown(
            status: MarkdayDeadlineStatus.passed,
            daysLeft: 0,
          ),
        ),
        'Clôturé',
      );
    });
  });

  group('deadline exports', () {
    test('eventsToIcs omits DTEND and writes CATEGORIES:DEADLINE', () {
      final deadline = MarkdayEvent(
        title: 'Resume deadline',
        date: DateTime.utc(2026, 12, 22, 23, 59),
        end: DateTime.utc(2026, 12, 25, 18, 0),
        description: 'Submit PDF',
        isDeadline: true,
      );
      final ordinary = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 23, 18, 0),
        end: DateTime.utc(2026, 12, 23, 19, 30),
      );

      final ics = eventsToIcs(
        [deadline, ordinary],
        now: DateTime.utc(2026, 12, 20, 8, 0),
      );
      final blocks = _unfold(ics).split('BEGIN:VEVENT').skip(1).toList();
      expect(blocks, hasLength(2));

      final deadlineBlock = blocks[0];
      expect(deadlineBlock, contains('DTSTART:20261222T235900Z'));
      expect(deadlineBlock, isNot(contains('DTEND:')));
      expect(deadlineBlock, contains('CATEGORIES:DEADLINE'));
      expect(deadlineBlock, contains('SUMMARY:Resume deadline'));
      expect(deadlineBlock, contains('DESCRIPTION:Submit PDF'));

      final ordinaryBlock = blocks[1];
      expect(ordinaryBlock, contains('DTSTART:20261223T180000Z'));
      expect(ordinaryBlock, contains('DTEND:20261223T193000Z'));
      expect(ordinaryBlock, isNot(contains('CATEGORIES:')));
    });

    test('eventsToIcs omits DTEND for recurring deadlines', () {
      final recurringDeadline = MarkdayEvent(
        title: 'Weekly lab submission',
        date: DateTime.utc(2026, 12, 4, 23, 59),
        end: DateTime.utc(2026, 12, 5, 12, 0),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 3,
        ),
        isDeadline: true,
      );

      final ics = eventsToIcs(
        [recurringDeadline],
        now: DateTime.utc(2026, 12, 1),
      );
      final lines = _unfold(ics).split('\r\n');

      expect(lines, contains('DTSTART:20261204T235900Z'));
      expect(lines, contains('RRULE:FREQ=WEEKLY;COUNT=3'));
      expect(lines, contains('CATEGORIES:DEADLINE'));
      expect(ics, isNot(contains('DTEND:')));
    });

    test('calendar links use zero duration at due instant for deadlines', () {
      final deadline = MarkdayEvent(
        title: 'Apply by 11:59 PM',
        date: DateTime.utc(2026, 12, 22, 23, 59),
        end: DateTime.utc(2026, 12, 25, 17, 0),
        description: 'Portal link',
        isDeadline: true,
      );

      final google = googleCalendarLink(deadline);
      expect(
        google.queryParameters['dates'],
        '20261222T235900Z/20261222T235900Z',
      );
      expect(google.queryParameters['text'], 'Apply by 11:59 PM');

      final outlook = outlookCalendarLink(deadline);
      expect(outlook.queryParameters['startdt'], '2026-12-22T23:59:00Z');
      expect(outlook.queryParameters['enddt'], '2026-12-22T23:59:00Z');

      // Explicit duration still wins if a caller requests one.
      final withDuration = googleCalendarLink(
        deadline,
        duration: const Duration(minutes: 30),
      );
      expect(
        withDuration.queryParameters['dates'],
        '20261222T235900Z/20261223T002900Z',
      );
      final outlookWithDuration = outlookCalendarLink(
        deadline,
        duration: const Duration(minutes: 30),
      );
      expect(
        outlookWithDuration.queryParameters['enddt'],
        '2026-12-23T00:29:00Z',
      );
    });
  });

  group('deadlines ignore end in layouts and search', () {
    final deadline = MarkdayEvent(
      title: 'Registration closes',
      date: DateTime(2026, 12, 10, 23, 59),
      end: DateTime(2026, 12, 13, 18, 0),
      group: 'Acme Corp',
      isDeadline: true,
    );

    test('eventCoversDay and buildGridEvents keep it on one day', () {
      expect(eventCoversDay(deadline, DateTime(2026, 12, 10)), isTrue);
      expect(eventCoversDay(deadline, DateTime(2026, 12, 11)), isFalse);

      final gridDays = [
        for (var d = 7; d <= 13; d++) DateTime(2026, 12, d),
      ];
      final grid = buildGridEvents([deadline], gridDays);
      expect(grid.singleDayEventsByDay[DateTime(2026, 12, 10)], [deadline]);
      expect(grid.singleDayEventsByDay[DateTime(2026, 12, 11)], isNull);
      expect(grid.weekLayouts.single.segments, isEmpty);
    });

    test('week view, timeline, and search ignore end for deadlines', () {
      expect(showsInAllDayStrip(deadline), isFalse);
      expect(occurrenceEnd(deadline, deadline.date), isNull);

      final row = layoutGroupOccurrences(
        group: 'Acme Corp',
        events: [deadline],
        firstDay: DateTime(2026, 12, 10),
        lastDay: DateTime(2026, 12, 15),
        dayWidth: 40,
      );
      expect(row.bars.single.daySpan, 1);

      final matches = searchEvents(
        [deadline],
        'registration',
        firstDay: DateTime(2026, 12, 11),
        lastDay: DateTime(2026, 12, 15),
      );
      expect(matches, isEmpty);
    });
  });

  group('deadline UI', () {
    testWidgets('calendar shows diamond markers and prioritises deadlines',
        (tester) async {
      final day = DateTime(2026, 12, 10);
      await tester.pumpWidget(_wrap(MarkdayCalendar(
        initialMonth: DateTime(2026, 12),
        events: [
          MarkdayEvent(title: 'Event 1', date: day, color: Colors.blue),
          MarkdayEvent(title: 'Event 2', date: day, color: Colors.green),
          MarkdayEvent(title: 'Event 3', date: day, color: Colors.orange),
          MarkdayEvent(
            title: 'Resume deadline',
            date: DateTime(2026, 12, 10, 23, 59),
            color: Colors.red,
            isDeadline: true,
          ),
        ],
      )));

      final dots =
          tester.widgetList<MarkerDot>(find.byType(MarkerDot)).toList();
      expect(dots, hasLength(3));
      expect(dots.first.isDeadline, isTrue);
      expect(dots[1].isDeadline, isFalse);
      expect(dots[2].isDeadline, isFalse);
      expect(find.text('+1'), findsOneWidget);
    });

    testWidgets('dimPastDays fades deadline diamond markers to alpha 97',
        (tester) async {
      final pastDay = DateTime(2020, 1, 10, 23, 59);
      await tester.pumpWidget(_wrap(MarkdayCalendar(
        initialMonth: DateTime(2020, 1),
        dimPastDays: true,
        events: [
          MarkdayEvent(
            title: 'Past deadline',
            date: pastDay,
            color: Colors.red,
            isDeadline: true,
          ),
        ],
      )));

      final dot = tester.widget<MarkerDot>(find.byType(MarkerDot));
      expect(dot.isDeadline, isTrue);
      // ignore: deprecated_member_use
      expect(dot.color.alpha, 97);
    });

    testWidgets('MarkdayDayEvents shows Due time, flag icon, and 24-hour time',
        (tester) async {
      final day = DateTime(2026, 12, 22);
      final events = [
        MarkdayEvent(
          title: 'Pre-placement talk',
          date: DateTime(2026, 12, 22, 16, 0),
        ),
        MarkdayEvent(
          title: 'Coding round',
          date: DateTime(2026, 12, 22, 17, 0),
          end: DateTime(2026, 12, 22, 18, 30),
        ),
        MarkdayEvent(
          title: 'Overnight sprint',
          date: DateTime(2026, 12, 22, 19, 0),
          end: DateTime(2026, 12, 23, 9, 30),
        ),
        MarkdayEvent(
          title: 'Resume deadline',
          date: DateTime(2026, 12, 22, 23, 59),
          color: Colors.red,
          description: 'Upload PDF',
          isDeadline: true,
        ),
      ];

      await tester.pumpWidget(
        _wrap(MarkdayDayEvents(day: day, events: events)),
      );
      expect(find.text('Due 11:59 PM · Upload PDF'), findsOneWidget);
      expect(find.text('4:00 PM'), findsOneWidget);
      expect(find.text('5:00 PM – 6:30 PM'), findsOneWidget);
      expect(find.text('7:00 PM – Dec 23, 9:30 AM'), findsOneWidget);
      expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
      expect(find.byType(CircleAvatar), findsNWidgets(3));

      // Leading slots align titles on the same vertical axis.
      expect(
        tester.getTopLeft(find.text('Pre-placement talk')).dx,
        tester.getTopLeft(find.text('Resume deadline')).dx,
      );

      // Respects 24-hour clock format on both event and deadline rows.
      await tester.pumpWidget(
        _wrap(
          MarkdayDayEvents(day: day, events: events),
          alwaysUse24Hour: true,
        ),
      );
      expect(find.text('Due 23:59 · Upload PDF'), findsOneWidget);
      expect(find.text('16:00'), findsOneWidget);
      expect(find.text('17:00 – 18:30'), findsOneWidget);
      expect(find.text('19:00 – Dec 23, 09:30'), findsOneWidget);
    });

    testWidgets(
        'MarkdayAgenda shows countdowns, closed styling, and recurring occurrences',
        (tester) async {
      final now = DateTime(2026, 12, 21, 12, 0);
      final events = [
        MarkdayEvent(
          title: 'Past deadline',
          date: DateTime(2026, 12, 20, 23, 59),
          color: Colors.red,
          isDeadline: true,
        ),
        MarkdayEvent(
          title: 'Morning cutoff',
          date: DateTime(2026, 12, 21, 9, 0),
          color: Colors.red,
          isDeadline: true,
        ),
        MarkdayEvent(
          title: 'Tonight form',
          date: DateTime(2026, 12, 21, 23, 59),
          color: Colors.red,
          isDeadline: true,
        ),
        MarkdayEvent(
          title: 'Weekly lab',
          date: DateTime(2026, 12, 16, 23, 59),
          color: Colors.indigo,
          recurrence: MarkdayRecurrence(
            frequency: MarkdayFrequency.weekly,
            count: 3, // Dec 16, Dec 23, Dec 30
          ),
          isDeadline: true,
        ),
      ];

      await tester.pumpWidget(_wrap(MarkdayAgenda(
        events: events,
        startDate: DateTime(2026, 12, 20),
        now: now,
      )));

      expect(find.text('Closed'), findsNWidgets(2));
      expect(find.text('Due today'), findsOneWidget);
      expect(find.text('2 days left'), findsOneWidget);
      expect(find.text('9 days left'), findsOneWidget);
      expect(find.byIcon(Icons.flag_outlined), findsNWidgets(2));
      expect(find.byIcon(Icons.flag_rounded), findsNWidgets(3));

      final pastTitle = tester.widget<Text>(find.text('Past deadline'));
      expect(pastTitle.style?.decoration, TextDecoration.lineThrough);

      final todayOpenTitle = tester.widget<Text>(find.text('Tonight form'));
      expect(todayOpenTitle.style?.decoration, isNull);
    });

    testWidgets('dark theme upcoming badge maintains >= 4.5 contrast',
        (tester) async {
      final now = DateTime(2026, 12, 21, 12, 0);
      await tester.pumpWidget(_wrap(
        MarkdayAgenda(
          events: [
            MarkdayEvent(
              title: 'Dark indigo deadline',
              date: DateTime(2026, 12, 24, 23, 59),
              color: const Color(0xFF1A237E),
              isDeadline: true,
            ),
          ],
          startDate: DateTime(2026, 12, 21),
          now: now,
        ),
        theme: ThemeData.dark(),
      ));

      final badgeText = tester.widget<Text>(find.text('3 days left'));
      final badgeBox = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('3 days left'),
              matching: find.byType(Container),
            )
            .first,
      );
      final bg = (badgeBox.decoration! as BoxDecoration).color!;
      expect(
        colorContrastRatio(badgeText.style!.color!, bg),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('week view eventLabel announces Due time for deadlines',
        (tester) async {
      late String label;
      await tester.pumpWidget(_wrap(Builder(builder: (context) {
        label = eventLabel(
          context,
          'Resume deadline',
          DateTime(2026, 12, 22, 23, 59),
          null,
          withDates: false,
          isDeadline: true,
        );
        return Text(label);
      })));

      expect(label, 'Resume deadline, Due 11:59 PM');
    });

    testWidgets('MarkdayWeekView renders flag icon on wide deadline blocks',
        (tester) async {
      final day = DateTime(2026, 12, 22, 10, 0);
      await tester.pumpWidget(_wrap(SizedBox(
        width: 900,
        height: 600,
        child: MarkdayWeekView(
          initialWeek: DateTime(2026, 12, 21),
          events: [
            MarkdayEvent(
              title: 'Resume deadline',
              date: day,
              isDeadline: true,
            ),
          ],
        ),
      )));

      expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
    });

    testWidgets(
        'MarkdayAgenda transitions cleanly across midnight and due time',
        (tester) async {
      final deadline = MarkdayEvent(
        title: 'Midnight cutoff test',
        date: DateTime(2026, 12, 22, 23, 59),
        isDeadline: true,
      );

      Future<void> pumpAt(DateTime now) => tester.pumpWidget(_wrap(
            MarkdayAgenda(
              events: [deadline],
              startDate: DateTime(2026, 12, 21),
              now: now,
            ),
          ));

      // Just before midnight on Dec 21 -> 1 day left (singular).
      await pumpAt(DateTime(2026, 12, 21, 23, 59, 59));
      expect(find.text('1 day left'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.text('Midnight cutoff test'))
            .style
            ?.decoration,
        isNull,
      );

      // Right at midnight on Dec 22 -> Due today.
      await pumpAt(DateTime(2026, 12, 22, 0, 0, 0));
      expect(find.text('Due today'), findsOneWidget);

      // One second before due time -> still Due today.
      await pumpAt(DateTime(2026, 12, 22, 23, 58, 59));
      expect(find.text('Due today'), findsOneWidget);

      // Exact due time -> Closed with strikethrough.
      await pumpAt(DateTime(2026, 12, 22, 23, 59, 0));
      expect(find.text('Closed'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.text('Midnight cutoff test'))
            .style
            ?.decoration,
        TextDecoration.lineThrough,
      );
    });

    testWidgets(
        'custom deadlineLabels and narrow 320px phone width render cleanly',
        (tester) async {
      final labels = MarkdayDeadlineLabels(
        dueLabel: (time) => 'Submit by $time',
        dueToday: 'Last day',
        daysLeft: (days) => '${days}d left',
        closed: 'Ended',
      );

      await tester.pumpWidget(_wrap(SizedBox(
        width: 320,
        height: 400,
        child: MarkdayAgenda(
          events: [
            MarkdayEvent(
              title:
                  'Very long placement registration form deadline for software engineering role',
              date: DateTime(2026, 12, 24, 23, 59),
              description: 'Upload updated resume PDF',
              isDeadline: true,
            ),
          ],
          startDate: DateTime(2026, 12, 21),
          now: DateTime(2026, 12, 21, 10, 0),
          deadlineLabels: labels,
        ),
      )));

      expect(find.text('Submit by 11:59 PM · Upload updated resume PDF'),
          findsOneWidget);
      expect(find.text('3d left'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'rescheduled recurring deadline uses moved start for display and countdown',
        (tester) async {
      final original = DateTime(2026, 12, 23, 23, 59);
      final moved = DateTime(2026, 12, 24, 18, 0);
      final deadline = MarkdayEvent(
        title: 'Weekly lab deadline',
        date: DateTime(2026, 12, 16, 23, 59),
        end: DateTime(2026, 12, 19, 12, 0),
        isDeadline: true,
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
          rescheduled: {original: moved},
        ),
      );

      await tester.pumpWidget(_wrap(MarkdayAgenda(
        events: [deadline],
        startDate: DateTime(2026, 12, 23),
        now: DateTime(2026, 12, 24, 19, 0),
      )));

      expect(find.text('Due 6:00 PM'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Due 11:59 PM'), findsNothing);
    });

    test(
        'rescheduled deadline .ics override has CATEGORIES:DEADLINE and no DTEND',
        () {
      final original = DateTime.utc(2026, 12, 23, 23, 59);
      final moved = DateTime.utc(2026, 12, 24, 18, 0);
      final deadline = MarkdayEvent(
        title: 'Weekly lab deadline',
        date: DateTime.utc(2026, 12, 16, 23, 59),
        end: DateTime.utc(2026, 12, 18, 12, 0),
        isDeadline: true,
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
          rescheduled: {original: moved},
        ),
      );

      final ics = eventsToIcs([deadline], now: DateTime.utc(2026, 12, 15));
      final blocks = _unfold(ics).split('BEGIN:VEVENT').skip(1).toList();
      expect(blocks, hasLength(2));
      for (final block in blocks) {
        expect(block, contains('CATEGORIES:DEADLINE'));
        expect(block, isNot(contains('DTEND:')));
      }
      expect(blocks[1], contains('RECURRENCE-ID:20261223T235900Z'));
      expect(blocks[1], contains('DTSTART:20261224T180000Z'));
    });

    testWidgets(
        'deadline with url keeps link icon, tap callback, and countdown badge',
        (tester) async {
      Uri? tapped;
      final url = Uri.parse('https://example.com/apply');
      final deadline = MarkdayEvent(
        title: 'Apply online',
        date: DateTime(2026, 12, 24, 23, 59),
        url: url,
        isDeadline: true,
      );

      await tester.pumpWidget(_wrap(MarkdayAgenda(
        events: [deadline],
        startDate: DateTime(2026, 12, 21),
        now: DateTime(2026, 12, 21, 10, 0),
        onUrlTap: (value) => tapped = value,
      )));

      expect(find.text('3 days left'), findsOneWidget);
      expect(find.byIcon(Icons.link), findsOneWidget);
      await tester.tap(find.text('Apply online'));
      expect(tapped, url);
    });

    testWidgets(
        'deadline with stray end never appears as an ongoing multi-day event',
        (tester) async {
      final deadline = MarkdayEvent(
        title: 'Past deadline with end',
        date: DateTime(2026, 12, 19, 23, 59),
        end: DateTime(2026, 12, 25, 18, 0),
        isDeadline: true,
      );

      await tester.pumpWidget(_wrap(MarkdayAgenda(
        events: [deadline],
        startDate: DateTime(2026, 12, 21),
        now: DateTime(2026, 12, 21, 10, 0),
      )));

      expect(find.text('Past deadline with end'), findsNothing);
      expect(find.text('No upcoming events.'), findsOneWidget);
    });

    test('deadline calendar links include url in details and body', () {
      final url = Uri.parse('https://example.com/form');
      final deadline = MarkdayEvent(
        title: 'Submit form',
        date: DateTime.utc(2026, 12, 22, 23, 59),
        description: 'Portal closes strictly',
        url: url,
        isDeadline: true,
      );

      final google = googleCalendarLink(deadline);
      expect(
        google.queryParameters['dates'],
        '20261222T235900Z/20261222T235900Z',
      );
      expect(
        google.queryParameters['details'],
        'Portal closes strictly\nhttps://example.com/form',
      );

      final outlook = outlookCalendarLink(deadline);
      expect(outlook.queryParameters['startdt'], '2026-12-22T23:59:00Z');
      expect(outlook.queryParameters['enddt'], '2026-12-22T23:59:00Z');
      expect(
        outlook.queryParameters['body'],
        'Portal closes strictly\nhttps://example.com/form',
      );
    });

    for (final linked in [false, true]) {
      testWidgets(
          'MarkdayAgenda switches to Closed right when due time passes'
          '${linked ? ' (with controller)' : ''}', (tester) async {
        var clock = DateTime(2026, 12, 22, 17, 58, 30);
        currentTime = () => clock;
        addTearDown(() => currentTime = DateTime.now);

        Future<void> advance(Duration delta) async {
          clock = clock.add(delta);
          await tester.pump(delta);
          await tester.pump();
        }

        final controller = linked ? MarkdayController() : null;
        if (controller != null) addTearDown(controller.dispose);

        await tester.pumpWidget(_wrap(MarkdayAgenda(
          controller: controller,
          events: [
            MarkdayEvent(
              title: 'Portal submission',
              date: DateTime(2026, 12, 22, 18, 0),
              description: 'Upload PDF',
              isDeadline: true,
            ),
          ],
        )));

        expect(find.text('Due today'), findsOneWidget);
        expect(find.text('Closed'), findsNothing);
        expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Portal submission')).style?.decoration,
          isNull,
        );

        await advance(const Duration(seconds: 60));
        await advance(const Duration(seconds: 29));
        expect(find.text('Due today'), findsOneWidget);
        expect(find.text('Closed'), findsNothing);

        await advance(const Duration(seconds: 1));
        expect(find.text('Closed'), findsOneWidget);
        expect(find.text('Due today'), findsNothing);
        expect(find.byIcon(Icons.flag_outlined), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Portal submission')).style?.decoration,
          TextDecoration.lineThrough,
        );
      });
    }

    testWidgets(
        'MarkdayAgenda rebuilds on rescheduled due time and updated sooner deadlines',
        (tester) async {
      var clock = DateTime(2026, 12, 22, 17, 58, 0);
      currentTime = () => clock;
      addTearDown(() => currentTime = DateTime.now);

      Future<void> advance(Duration delta) async {
        clock = clock.add(delta);
        await tester.pump(delta);
        await tester.pump();
      }

      final original = DateTime(2026, 12, 22, 23, 59);
      final moved = DateTime(2026, 12, 22, 18, 0);
      final recurringDeadline = MarkdayEvent(
        title: 'Lab handoff',
        date: DateTime(2026, 12, 15, 23, 59),
        isDeadline: true,
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
          rescheduled: {original: moved},
        ),
      );

      await tester
          .pumpWidget(_wrap(MarkdayAgenda(events: [recurringDeadline])));
      expect(find.text('Due today'), findsOneWidget);

      // Update with a sooner deadline due in 20 seconds.
      await tester.pumpWidget(_wrap(MarkdayAgenda(
        events: [
          recurringDeadline,
          MarkdayEvent(
            title: 'Quick form',
            date: DateTime(2026, 12, 22, 17, 58, 20),
            isDeadline: true,
          ),
        ],
      )));

      expect(find.text('Due today'), findsNWidgets(2));
      await advance(const Duration(seconds: 20));
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Due today'), findsOneWidget);

      await advance(const Duration(seconds: 100));
      expect(find.text('Closed'), findsNWidgets(2));
      expect(find.text('Due today'), findsNothing);
    });

    testWidgets(
        'MarkdayAgenda with explicit now does not switch when currentTime moves',
        (tester) async {
      var clock = DateTime(2026, 12, 22, 17, 59, 30);
      currentTime = () => clock;
      addTearDown(() => currentTime = DateTime.now);

      await tester.pumpWidget(_wrap(MarkdayAgenda(
        now: DateTime(2026, 12, 22, 17, 59, 30),
        events: [
          MarkdayEvent(
            title: 'Pinned check',
            date: DateTime(2026, 12, 22, 18, 0),
            isDeadline: true,
          ),
        ],
      )));

      clock = DateTime(2026, 12, 22, 18, 5, 0);
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('Due today'), findsOneWidget);
      expect(find.text('Closed'), findsNothing);
    });

    testWidgets(
        'MarkdayWeekView uses custom deadlineLabels for blocks and +N semantics',
        (tester) async {
      final semantics = tester.ensureSemantics();

      final labels = MarkdayDeadlineLabels(
        dueLabel: (time) => 'Échéance $time',
      );

      await tester.pumpWidget(_wrap(SizedBox(
        width: 360,
        height: 600,
        child: MarkdayWeekView(
          initialWeek: DateTime(2026, 12, 21),
          deadlineLabels: labels,
          events: [
            MarkdayEvent(
              title: 'Resume deadline',
              date: DateTime(2026, 12, 22, 18, 0),
              isDeadline: true,
            ),
            // Force a second deadline into the +N overflow on a narrow 360px week.
            MarkdayEvent(
              title: 'Overlap A',
              date: DateTime(2026, 12, 23, 18, 0),
              end: DateTime(2026, 12, 23, 19, 0),
            ),
            MarkdayEvent(
              title: 'Overlap B',
              date: DateTime(2026, 12, 23, 18, 0),
              end: DateTime(2026, 12, 23, 19, 0),
            ),
            MarkdayEvent(
              title: 'Hidden deadline',
              date: DateTime(2026, 12, 23, 18, 0),
              isDeadline: true,
            ),
          ],
        ),
      )));

      expect(
        find.bySemanticsLabel('Resume deadline, Échéance 6:00 PM'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
            '+2\nOverlap B, 6:00 PM – 7:00 PM\nHidden deadline, Échéance 6:00 PM'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    test(
        'withoutRepeats keeps event and deadline with same title and date distinct',
        () {
      final date = DateTime(2026, 12, 22, 18, 0);
      final event = MarkdayEvent(title: 'Placement check', date: date);
      final deadline = MarkdayEvent(
        title: 'Placement check',
        date: date,
        isDeadline: true,
      );
      final duplicateDeadline = MarkdayEvent(
        title: 'Placement check',
        date: date,
        isDeadline: true,
      );

      final result = withoutRepeats([event, deadline, duplicateDeadline]);
      expect(result, hasLength(2));
      expect(result[0].isDeadline, isFalse);
      expect(result[1].isDeadline, isTrue);
    });

    testWidgets(
        'closed deadline title, subtitle, and badges meet >= 4.5 contrast in light and dark themes',
        (tester) async {
      final themes = {
        'ThemeData.light': ThemeData.light(),
        'ThemeData.dark': ThemeData.dark(),
        'Seed.light': ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B435E)),
        ),
        'Seed.dark': ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1B435E),
            brightness: Brightness.dark,
          ),
        ),
      };
      final now = DateTime(2026, 12, 22, 12, 0);

      for (final entry in themes.entries) {
        final theme = entry.value;
        final colors = theme.colorScheme;
        await tester.pumpWidget(_wrap(
          MarkdayAgenda(
            startDate: DateTime(2026, 12, 22),
            now: now,
            events: [
              MarkdayEvent(
                title: 'Closed form',
                date: DateTime(2026, 12, 22, 9, 0),
                description: 'Registration closed',
                isDeadline: true,
              ),
              MarkdayEvent(
                title: 'Open today',
                date: DateTime(2026, 12, 22, 23, 59),
                isDeadline: true,
              ),
            ],
          ),
          theme: theme,
        ));
        await tester.pumpAndSettle();

        final titleText = tester.widget<Text>(find.text('Closed form'));
        final subtitleText =
            tester.widget<Text>(find.text('Due 9:00 AM · Registration closed'));
        expect(
          colorContrastRatio(titleText.style!.color!, colors.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} closed title vs surface',
        );
        expect(
          colorContrastRatio(subtitleText.style!.color!, colors.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} closed subtitle vs surface',
        );
        expect(
          colorContrastRatio(
              titleText.style!.color!, colors.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} closed title vs surfaceContainerLow',
        );
        expect(
          colorContrastRatio(
              subtitleText.style!.color!, colors.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} closed subtitle vs surfaceContainerLow',
        );
        expect(
          colorContrastRatio(titleText.style!.color!, colors.surface),
          lessThan(colorContrastRatio(colors.onSurface, colors.surface)),
          reason: '${entry.key} closed title remains muted vs active title',
        );

        for (final badgeLabel in ['Closed', 'Due today']) {
          final badgeText = tester.widget<Text>(find.text(badgeLabel));
          final badgeBox = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text(badgeLabel),
                  matching: find.byType(Container),
                )
                .first,
          );
          final bg = (badgeBox.decoration! as BoxDecoration).color!;
          expect(
            colorContrastRatio(badgeText.style!.color!, bg),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} $badgeLabel badge contrast',
          );
        }
      }
    });
  });
}
