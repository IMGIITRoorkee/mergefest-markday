import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/date_utils.dart';
import 'package:markday/src/event_layout.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/week_layout.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

/// A time in UTC that the device's time zone shows 5 hours 30 minutes later,
/// like India does.
///
/// CI runs in UTC, where `DateTime.utc(...).toLocal()` changes nothing, so a
/// plain UTC time can't tell code that converts it from code that doesn't, and
/// a test using one passes without the fix. This one converts by the same
/// offset on every computer: only [toLocal] moves the time. Code that reads
/// its fields as they are, as markday used to, sees the UTC day and fails
/// whatever the time zone of the computer.
class UtcInIndia implements DateTime {
  UtcInIndia(int year, int month, int day, [int hour = 0, int minute = 0])
      : _utc = DateTime.utc(year, month, day, hour, minute);

  final DateTime _utc;

  @override
  DateTime toLocal() {
    final shifted = _utc.add(const Duration(hours: 5, minutes: 30));
    // Built from its fields, as add() keeps the time in UTC.
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  @override
  DateTime toUtc() => _utc;

  @override
  bool get isUtc => true;

  @override
  int get year => _utc.year;
  @override
  int get month => _utc.month;
  @override
  int get day => _utc.day;
  @override
  int get hour => _utc.hour;
  @override
  int get minute => _utc.minute;
  @override
  int get second => _utc.second;
  @override
  int get millisecond => _utc.millisecond;
  @override
  int get microsecond => _utc.microsecond;
  @override
  int get weekday => _utc.weekday;

  @override
  int get millisecondsSinceEpoch => _utc.millisecondsSinceEpoch;
  @override
  int get microsecondsSinceEpoch => _utc.microsecondsSinceEpoch;

  @override
  String get timeZoneName => 'UTC';
  @override
  Duration get timeZoneOffset => Duration.zero;

  @override
  bool isAfter(DateTime other) => _utc.isAfter(other);
  @override
  bool isBefore(DateTime other) => _utc.isBefore(other);
  @override
  bool isAtSameMomentAs(DateTime other) => _utc.isAtSameMomentAs(other);
  @override
  int compareTo(DateTime other) => _utc.compareTo(other);
  @override
  Duration difference(DateTime other) => _utc.difference(other);
  @override
  DateTime add(Duration duration) => _utc.add(duration);
  @override
  DateTime subtract(Duration duration) => _utc.subtract(duration);

  @override
  String toIso8601String() => _utc.toIso8601String();
  @override
  String toString() => _utc.toString();

  @override
  bool operator ==(Object other) => other is DateTime && _utc == other;
  @override
  int get hashCode => _utc.hashCode;
}

// 20:00 UTC on the 15th is 1:30 am on the 16th in India.
final dec15 = DateTime(2026, 12, 15);
final dec16 = DateTime(2026, 12, 16);
final dec17 = DateTime(2026, 12, 17);

MarkdayEvent utcEvent(
  DateTime date, {
  DateTime? end,
  String title = 'Online assessment',
}) =>
    MarkdayEvent(title: title, date: date, end: end);

/// The events on each day of December 2026's grid.
Map<DateTime, List<MarkdayEvent>> onEachDay(List<MarkdayEvent> events) =>
    buildGridEvents(events, monthGridDays(DateTime(2026, 12))).allEventsByDay;

void main() {
  group('an event in UTC', () {
    test('goes on the day it happens in the device\'s time zone', () {
      final event = utcEvent(UtcInIndia(2026, 12, 15, 20));

      final days = onEachDay([event]);

      expect(days[dec16], [event]);
      expect(days[dec15], isNull);
      expect(eventCoversDay(event, dec16), isTrue);
      expect(eventCoversDay(event, dec15), isFalse);
    });

    test('goes on the right day just before and after midnight', () {
      // 23:59 and 00:00 in India.
      final before = utcEvent(UtcInIndia(2026, 12, 15, 18, 29));
      final after = utcEvent(UtcInIndia(2026, 12, 15, 18, 30));

      final days = onEachDay([before, after]);

      expect(days[dec15], [before]);
      expect(days[dec16], [after]);
    });

    test('is returned at its local time', () {
      final event = utcEvent(UtcInIndia(2026, 12, 15, 20));

      expect(
        occurrencesBetween(event, dec15, dec17),
        [DateTime(2026, 12, 16, 1, 30)],
      );
      expect(occurrencesBetween(event, dec15, dec15), isEmpty);
    });

    test('ends on the day its end is in the device\'s time zone', () {
      // From 1:30 am on the 16th to exactly midnight at the end of that day,
      // which belongs to the 16th only. Read as it is written, it would run
      // from the 15th into the 16th.
      final event = utcEvent(
        UtcInIndia(2026, 12, 15, 20),
        end: UtcInIndia(2026, 12, 16, 18, 30),
      );

      expect(eventCoversDay(event, dec15), isFalse);
      expect(eventCoversDay(event, dec16), isTrue);
      expect(eventCoversDay(event, dec17), isFalse);
    });

    test('covers each day between a start and an end in UTC', () {
      final event = utcEvent(
        UtcInIndia(2026, 12, 15, 20),
        end: UtcInIndia(2026, 12, 17, 3),
      );

      final days = onEachDay([event]);

      expect(days[dec15], isNull);
      expect(days[dec16], [event]);
      expect(days[dec17], [event]);
    });

    test('is in the week view on its local day and time', () {
      final event = utcEvent(UtcInIndia(2026, 12, 15, 20));
      // A Monday, so the 15th is day 1 and the 16th is day 2.
      final days = weekSegments([event], DateTime(2026, 12, 14));

      expect(days[1], isEmpty);
      expect(days[2].single.start, const Duration(hours: 1, minutes: 30));
    });

    test('is found on its local day by a search', () {
      final event = utcEvent(UtcInIndia(2026, 12, 15, 20));

      expect(
        searchEvents([event], 'assessment', firstDay: dec15, lastDay: dec15),
        isEmpty,
      );
      final found =
          searchEvents([event], 'assessment', firstDay: dec16, lastDay: dec16);
      expect(found.map((match) => match.date), [DateTime(2026, 12, 16, 1, 30)]);
    });

    test('moves a repeating event to its local days', () {
      // Real times in UTC, so this holds in every time zone, but only a zone
      // other than UTC can tell the fix from the old code.
      final event = MarkdayEvent(
        title: 'Weekly round',
        date: DateTime.utc(2026, 12, 15, 20),
        recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
      );

      final first = DateTime(2026, 12, 14);
      final last = DateTime(2027, 1, 31);

      expect(occurrencesBetween(event, first, last), [
        for (var week = 0; week < 7; week++)
          DateTime.utc(2026, 12, 15 + 7 * week, 20).toLocal(),
      ]);
    });
  });

  group('an event that is not in UTC', () {
    test('stays on the day it is written with', () {
      final event = utcEvent(DateTime(2026, 12, 15, 20));

      final days = onEachDay([event]);

      expect(days[dec15], [event]);
      expect(days[dec16], isNull);
      expect(occurrencesBetween(event, dec15, dec15), [event.date]);
    });

    test('stays where it is just after midnight too', () {
      final event = utcEvent(DateTime(2026, 12, 16, 0, 1));

      final days = onEachDay([event]);

      expect(days[dec16], [event]);
      expect(days[dec15], isNull);
    });
  });

  group('shows a UTC event on the day and time of the calendar', () {
    final event = utcEvent(UtcInIndia(2026, 12, 15, 20));

    testWidgets('and reports it from onDaySelected', (tester) async {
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

      await tester.tap(find.text('15'));
      await tester.pump();
      expect(tappedDay, dec15);
      expect(tappedEvents, isEmpty);

      await tester.tap(find.text('16'));
      await tester.pump();
      expect(tappedDay, dec16);
      expect(tappedEvents, [event]);
    });

    testWidgets('and lists it with its local time', (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayDayEvents(day: dec16, events: [event])),
      );

      expect(find.text('Wednesday, December 16, 2026'), findsOneWidget);
      expect(find.text('1:30 AM'), findsOneWidget);
    });

    testWidgets('and groups it under its local day in the agenda',
        (tester) async {
      await tester.pumpWidget(
        wrap(MarkdayAgenda(events: [event], startDate: DateTime(2026, 12, 1))),
      );

      expect(find.text('Wednesday, December 16, 2026'), findsOneWidget);
      expect(find.text('Tuesday, December 15, 2026'), findsNothing);
      expect(find.text('1:30 AM'), findsOneWidget);
    });
  });
}
