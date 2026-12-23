import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

// A Tuesday in India whose UTC representation is Monday, even on UTC CI.
class _TuesdayInIndia extends Fake implements DateTime {
  @override
  final year = 2027;
  @override
  final month = 1;
  @override
  final day = 5;
  @override
  final weekday = DateTime.tuesday;
  @override
  final hour = 2;
  @override
  final minute = 0;
  @override
  final second = 0;
  @override
  final isUtc = false;
  @override
  DateTime toUtc() => DateTime.utc(2027, 1, 4, 20, 30);
}

MarkdayEvent _event(DateTime start, MarkdayRecurrence rule) =>
    MarkdayEvent(title: 'Weekly aptitude test', date: start, recurrence: rule);

List<String> _lines(MarkdayEvent event) =>
    eventsToIcs([event]).replaceAll('\r\n ', '').split('\r\n');

DateTime _parseIcsDateTime(String value) {
  final utc = value.endsWith('Z');
  final raw = utc ? value.substring(0, value.length - 1) : value;

  final year = int.parse(raw.substring(0, 4));
  final month = int.parse(raw.substring(4, 6));
  final day = int.parse(raw.substring(6, 8));
  final hour = int.parse(raw.substring(9, 11));
  final minute = int.parse(raw.substring(11, 13));
  final second = int.parse(raw.substring(13, 15));

  return utc
      ? DateTime.utc(year, month, day, hour, minute, second)
      : DateTime(year, month, day, hour, minute, second);
}

void _checkRoundTrip(MarkdayEvent event, DateTime end) {
  final lines = _lines(event);
  String field(String name) => lines
      .singleWhere((line) => line.startsWith('$name:'))
      .substring(name.length + 1);
  final start = _parseIcsDateTime(field('DTSTART'));
  final rule = MarkdayRecurrence.fromRRule(field('RRULE'), start: start);
  final dates =
      occurrencesBetween(_event(start, rule), event.date, end).toSet();
  for (final line in lines) {
    if (line.startsWith('RDATE:')) dates.add(_parseIcsDateTime(field('RDATE')));
    if (line.startsWith('EXDATE:')) {
      final exclusions =
          field('EXDATE').split(',').map(DateTime.parse).toList();

      dates.removeWhere(
        (date) => exclusions.any(date.isAtSameMomentAs),
      );
    }
  }
  expect(dates.toList()..sort(),
      occurrencesBetween(event, event.date, end).toList());
}

void main() {
  test('a move across New Year overrides just the original session', () {
    final event = MarkdayEvent(
      title: 'Mock interview',
      description: 'Room 2',
      url: Uri.parse('https://example.com/interview'),
      date: DateTime(2026, 12, 21, 9),
      end: DateTime(2026, 12, 21, 10),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 3,
        rescheduled: {DateTime(2026, 12, 28, 9): DateTime(2027, 1, 2, 14)},
      ),
    );
    final lines = _lines(event);
    final uid = lines.firstWhere((line) => line.startsWith('UID:'));
    final stamp = lines.firstWhere((line) => line.startsWith('DTSTAMP:'));
    expect(lines.where((line) => line == 'BEGIN:VEVENT'), hasLength(2));
    expect(
        lines,
        containsAllInOrder([
          'DTSTART:20261221T090000',
          'DTEND:20261221T100000',
          'RRULE:FREQ=WEEKLY;COUNT=3',
          'URL:https://example.com/interview',
          'END:VEVENT',
        ]));
    final override = lines.sublist(
        lines.lastIndexOf('BEGIN:VEVENT') + 1, lines.lastIndexOf('END:VEVENT'));
    expect(
        override,
        unorderedEquals([
          uid,
          stamp,
          'RECURRENCE-ID:20261228T090000',
          'DTSTART:20270102T140000',
          'DTEND:20270102T150000',
          'SUMMARY:Mock interview',
          'DESCRIPTION:Room 2',
          'URL:https://example.com/interview',
        ]));
    expect(lines.where((line) => line.startsWith('EXDATE:')), isEmpty);
  });

  test('a UTC replacement keeps the local source and the overnight duration',
      () {
    final start = DateTime(2026, 12, 21, 9);
    final moved = DateTime.utc(2027, 1, 2, 23, 30);
    final event = MarkdayEvent(
      title: 'Mock interview',
      date: start,
      end: DateTime(2026, 12, 21, 10),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        rescheduled: {start: moved},
      ),
    );
    final item = occurrenceDetailsBetween(event, moved, moved).single;
    expect(item.end, DateTime.utc(2027, 1, 3, 0, 30));
    expect(
        _lines(event),
        containsAll([
          'RECURRENCE-ID:20261221T090000',
          'DTSTART:20270102T233000Z',
          'DTEND:20270103T003000Z',
        ]));
  });

  test('UTC moves keep separate original starts at the same new time', () {
    final start = DateTime.utc(2026, 12, 21, 9);
    final moved = DateTime.utc(2027, 1, 2, 14);
    final rule = MarkdayRecurrence(
      frequency: MarkdayFrequency.weekly,
      until: DateTime.utc(2026, 12, 28),
      rescheduled: {start: moved, DateTime.utc(2026, 12, 28, 9): moved},
    );
    final lines = _lines(_event(start, rule));
    expect(lines.where((line) => line == 'BEGIN:VEVENT'), hasLength(3));
    expect(
        lines,
        containsAll([
          'RECURRENCE-ID:20261221T090000Z',
          'RECURRENCE-ID:20261228T090000Z',
        ]));
    expect(lines.where((line) => line == 'DTSTART:20270102T140000Z'),
        hasLength(2));
    expect(lines.where((line) => line.startsWith('DTEND:')), isEmpty);
    final restored = _lines(_event(start, rule.copyWith(rescheduled: {})));
    expect(restored.where((line) => line == 'BEGIN:VEVENT'), hasLength(1));
    expect(restored, isNot(contains('DTSTART:20270102T140000Z')));
  });

  test('ignored moves produce no exceptions and skips stay excluded', () {
    final start = DateTime(2026, 12, 21, 9);
    final skipped = DateTime(2026, 12, 28, 9);
    final moved = DateTime(2027, 1, 2, 14);
    final event = _event(
        start,
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 2,
          skipDates: {skipped},
          rescheduled: {
            start.toUtc(): moved,
            DateTime(2026, 12, 21, 10): moved,
            skipped: moved,
            DateTime(2027, 1, 4, 9): moved,
          },
        ));
    final lines = _lines(event);
    expect(lines, contains('EXDATE:20261228T090000'));
    expect(lines.where((line) => line == 'BEGIN:VEVENT'), hasLength(1));
    expect(occurrencesBetween(event, start, moved), [start]);
  });

  test('shifting past the March clock change keeps the 04:00 end', () {
    // Los Angeles springs forward on March 14. Only five hours elapse
    // overnight there, but the Monday occurrence still ends at 04:00.
    final event = MarkdayEvent(
      title: 'Night shift',
      date: DateTime(2027, 3, 13, 22),
      end: DateTime(2027, 3, 14, 4),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {DateTime.monday},
      ),
    );
    expect(
        _lines(event),
        containsAll([
          'DTSTART:20270315T220000',
          'DTEND:20270316T040000',
        ]));
  });

  test('moving a Wednesday start to Friday preserves the overnight duration',
      () {
    final event = MarkdayEvent(
      title: 'Night shift',
      date: DateTime(2027, 1, 6, 23, 30),
      end: DateTime(2027, 1, 7, 1),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {DateTime.friday},
        count: 3,
        skipDates: {DateTime(2027, 1, 6)},
      ),
    );
    expect(
        _lines(event),
        containsAll([
          'DTSTART:20270108T233000',
          'DTEND:20270109T010000',
          'RRULE:FREQ=WEEKLY;BYDAY=FR;COUNT=2',
          'RDATE:20270106T233000',
          'EXDATE:20270106T233000',
        ]));
    _checkRoundTrip(event, DateTime(2027, 2));
  });

  test('UTC series use UTC for both start and end and omit invalid ends', () {
    final start = DateTime.utc(2027, 1, 5, 14);
    List<String> exportWithEnd(DateTime end) => _lines(MarkdayEvent(
          title: 'Weekly test',
          date: start,
          end: end,
          recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
        ));
    expect(
        exportWithEnd(DateTime.utc(2027, 1, 5, 15).toLocal()),
        containsAll([
          'DTSTART:20270105T140000Z',
          'DTEND:20270105T150000Z',
        ]));
    for (final end in [start, start.subtract(const Duration(minutes: 1))]) {
      expect(exportWithEnd(end).where((line) => line.startsWith('DTEND:')),
          isEmpty);
    }
  });

  test('02:00 Tuesday stays Tuesday even when UTC is Monday', () {
    final lines = _lines(_event(
        _TuesdayInIndia(),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.tuesday},
          count: 4,
          skipDates: {DateTime(2027, 1, 12, 18), DateTime(2027, 1, 12)},
        )));
    expect(lines.where((l) => l == 'BEGIN:VEVENT'), hasLength(1));
    expect(
        lines,
        containsAll([
          'DTSTART:20270105T020000',
          'RRULE:FREQ=WEEKLY;BYDAY=TU;COUNT=4',
          'EXDATE:20270112T020000',
        ]));
  });

  test('inclusive until uses the local start time across a DST boundary', () {
    final event = _event(
        DateTime(2027, 3, 1, 23, 59, 59),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.friday, DateTime.monday},
          interval: 2,
          until: DateTime(2027, 3, 29),
        ));
    expect(
        _lines(event),
        contains(
            'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,FR;UNTIL=20270329T235959'));
    _checkRoundTrip(event, DateTime(2027, 5));
  });

  test('UTC dates stay UTC, including exclusions just after midnight', () {
    final event = _event(
        DateTime.utc(2027, 1, 1, 0, 1),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          until: DateTime(2027, 1, 7),
          skipDates: {DateTime(2027, 1, 4)},
        ));
    expect(
        _lines(event),
        containsAll([
          'DTSTART:20270101T000100Z',
          'RRULE:FREQ=DAILY;UNTIL=20270107T000100Z',
          'EXDATE:20270104T000100Z',
        ]));
    _checkRoundTrip(event, DateTime.utc(2027, 2));
  });

  test('skips consume count and long exclusion lists fold', () {
    final event = _event(
        DateTime(2027, 1, 5, 0, 1),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 10,
          skipDates: {for (var i = 0; i < 6; i++) DateTime(2027, 1, 5 + 7 * i)},
        ));
    expect(eventsToIcs([event]), contains('\r\n '));
    expect(_lines(event), contains('DTSTART:20270105T000100'));
    _checkRoundTrip(event, DateTime(2027, 6));
  });

  test('monthly dates from both ends of a month round trip', () {
    final event = _event(
        DateTime(2027, 1, 31, 10),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly,
          monthDays: {31, -1, 15},
          count: 8,
        ));
    expect(_lines(event),
        contains('RRULE:FREQ=MONTHLY;BYMONTHDAY=-1,15,31;COUNT=8'));
    _checkRoundTrip(event, DateTime(2028));
  });

  test('off-pattern Wednesday uses one count before the next active week', () {
    final event = _event(
        DateTime(2027, 1, 6, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          interval: 2,
          weekdays: {DateTime.monday},
          count: 4,
          skipDates: {DateTime(2027, 1, 18)},
        ));
    expect(
        _lines(event),
        containsAll([
          'DTSTART:20270118T090000',
          'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO;COUNT=3',
          'RDATE:20270106T090000',
          'EXDATE:20270118T090000',
        ]));
    _checkRoundTrip(event, DateTime(2027, 6));
  });

  test('off-pattern monthly start can itself be skipped', () {
    final event = _event(
        DateTime(2027, 2, 1, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly,
          monthDays: {31},
          until: DateTime(2027, 7, 31),
          skipDates: {DateTime(2027, 2, 1)},
        ));
    expect(_lines(event), contains('DTSTART:20270331T090000'));
    _checkRoundTrip(event, DateTime(2027, 12));
  });

  test('only the original date remains when no rule date is possible', () {
    for (final rule in [
      MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly, monthDays: {30}, interval: 12),
      MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.friday},
          count: 1),
      MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.friday},
          until: DateTime(2027, 2, 2)),
    ]) {
      final lines = _lines(_event(DateTime(2027, 2, 1), rule));
      expect(lines, contains('DTSTART:20270201T000000'));
      expect(
          lines.where((l) => l.startsWith('RRULE:') || l.startsWith('RDATE:')),
          isEmpty);
    }
  });
}
