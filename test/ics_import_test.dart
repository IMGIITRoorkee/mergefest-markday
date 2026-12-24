import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

void main() {
  test(
    'Google fixture parses all-day, timed, recurrence, EXDATE and moved event',
    () {
      final result = parseIcs(fixture('google-sanitized.ics'));

      expect(result.diagnostics, isEmpty);
      expect(result.events, hasLength(3));

      expect(
        result.events.map((event) => event.title),
        containsAll([
          'Test holiday',
          'Weekly test',
          'Moving interview',
        ]),
      );

      final holiday =
          result.events.singleWhere((event) => event.title == 'Test holiday');

      expect(holiday.date, DateTime(2026, 12, 25));
      expect(holiday.end, DateTime(2026, 12, 27));
      expect(
        holiday.description,
        'Line one, with comma; and semicolon\nLine two',
      );

      final weekly =
          result.events.singleWhere((event) => event.title == 'Weekly test');

      expect(weekly.recurrence, isNotNull);
      expect(weekly.recurrence!.frequency, MarkdayFrequency.weekly);
      expect(weekly.recurrence!.count, 5);
      expect(weekly.recurrence!.weekdays, {DateTime.tuesday});
      expect(
        weekly.recurrence!.skipDates,
        contains(DateTime.utc(2026, 12, 29)),
      );

      final moving = result.events
          .singleWhere((event) => event.title == 'Moving interview');

      expect(moving.recurrence, isNotNull);
      final originalDate = DateTime.utc(2027, 1, 12, 4, 30).toLocal();
      final movedDate = DateTime.utc(2027, 1, 14, 9, 30).toLocal();

      expect(
        moving.recurrence!.rescheduled,
        containsPair(originalDate, movedDate),
      );

      final occurrences = occurrenceDetailsBetween(
        moving,
        DateTime(2027, 1, 5),
        DateTime(2027, 1, 20),
      ).toList();

      expect(
        occurrences.any((occurrence) => occurrence.start == originalDate),
        isFalse,
      );

      final movedOccurrence = occurrences.singleWhere(
        (occurrence) => occurrence.originalStart == originalDate,
      );

      expect(movedOccurrence.start, movedDate);
    },
  );

  test('cancelled recurring occurrence is added to skipDates', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
CALSCALE:GREGORIAN
BEGIN:VEVENT
UID:weekly-cancel@example.invalid
DTSTART:20261221T043000Z
DTEND:20261221T053000Z
RRULE:FREQ=WEEKLY;COUNT=3
SUMMARY:Weekly lecture
END:VEVENT
BEGIN:VEVENT
UID:weekly-cancel@example.invalid
RECURRENCE-ID:20261228T043000Z
STATUS:CANCELLED
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final weekly = result.events.single;

    expect(weekly.title, 'Weekly lecture');
    expect(weekly.recurrence, isNotNull);
    expect(
      weekly.recurrence!.skipDates,
      contains(DateTime.utc(2026, 12, 28)),
    );
  });

  test('UTC weekly recurrence preserves calendar weekdays and EXDATE', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:timezone-weekly@example.invalid
DTSTART:20270104T200000Z
RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=4
EXDATE:20270111T200000Z
SUMMARY:Weekly meeting
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final event = result.events.single;

    expect(event.recurrence, isNotNull);
    expect(event.recurrence!.weekdays, {DateTime.monday});
    expect(
      event.recurrence!.skipDates,
      contains(DateTime.utc(2027, 1, 11)),
    );

    final recurrence = event.recurrence!;

    expect(recurrence.calendarStart, DateTime.utc(2027, 1, 4, 20));
    expect(recurrence.toLocalDateTime, isNotNull);
  });

  test('RDATE adds occurrences without consuming RRULE COUNT', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:rdate-weekly@example.invalid
DTSTART:20270104T100000Z
DTEND:20270104T110000Z
RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=2
RDATE:20270106T100000Z
EXDATE:20270106T100000Z
SUMMARY:Weekly meeting with extra date
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final event = result.events.single;

    expect(event.recurrence, isNotNull);
    expect(
      event.recurrence!.additionalDates,
      contains(
        DateTime.utc(2027, 1, 6, 10),
      ),
    );

    final occurrences = occurrencesBetween(
      event,
      DateTime(2027, 1, 4),
      DateTime(2027, 1, 12),
    ).toList();

    expect(occurrences, hasLength(2));

    expect(
      occurrences.map((date) => date.day),
      [4, 11],
    );
  });

  test(
    'Kolkata weekly recurrence uses calendar weekdays in New York',
    () async {
      const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:kolkata-weekly@example.invalid
DTSTART;TZID=Asia/Kolkata:20270104T013000
DTEND;TZID=Asia/Kolkata:20270104T023000
RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=4
EXDATE;TZID=Asia/Kolkata:20270111T013000
SUMMARY:Kolkata weekly meeting
END:VEVENT
END:VCALENDAR
''';

      final result = parseIcs(
        ics,
        timezoneResolver: (tzid, wallTime) {
          if (tzid != 'Asia/Kolkata') return null;

          return DateTime.utc(
            wallTime.year,
            wallTime.month,
            wallTime.day,
            wallTime.hour,
            wallTime.minute,
            wallTime.second,
          ).subtract(const Duration(hours: 5, minutes: 30));
        },
      );

      expect(result.diagnostics, isEmpty);
      expect(result.events, hasLength(1));

      final event = result.events.single;

      final occurrences = occurrencesBetween(
        event,
        DateTime(2027, 1, 3),
        DateTime(2027, 1, 25),
      ).toList();

      expect(occurrences, hasLength(3));

      expect(
        occurrences.map((date) => date.weekday),
        everyElement(DateTime.sunday),
      );

      expect(
        occurrences.map((date) => date.day),
        [3, 17, 24],
      );
    },
    skip: Platform.environment['TZ'] != 'America/New_York',
  );

  test('imports event URL', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:event-url@example.invalid
DTSTART:20270104T100000Z
DTEND:20270104T110000Z
SUMMARY:Project meeting
URL:https://example.com/meeting
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));
    expect(
      result.events.single.url,
      Uri.parse('https://example.com/meeting'),
    );
  });

  test('empty calendar returns no events', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, isEmpty);
  });

  test('Outlook fixture parses folded text and reports unsupported YEARLY', () {
    final result = parseIcs(fixture('outlook-sanitized.ics'));

    final timed = result.events
        .singleWhere((event) => event.title == 'Outlook timed test');
    expect(
      timed.date,
      DateTime.utc(2026, 12, 23, 14).toLocal(),
    );
    expect(
      timed.end,
      DateTime.utc(2026, 12, 23, 15, 30).toLocal(),
    );
    expect(
      timed.description,
      'Long description with a comma, a semicolon; and a folded continuation line',
    );
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('YEARLY'));
    final yearly = result.events
        .singleWhere((event) => event.title == 'Unsupported yearly test');

    expect(yearly.date, DateTime(2026, 12, 31));
    expect(yearly.recurrence, isNull);
  });

  test('unsupported HOURLY recurrence skips the event and emits a diagnostic',
      () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:hourly@example.invalid
DTSTART:20261225T100000Z
DTEND:20261225T110000Z
RRULE:FREQ=HOURLY
SUMMARY:Hourly test
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('HOURLY'));
  });

  test('unsupported BYMONTH recurrence skips the event and emits a diagnostic',
      () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:bymonth@example.invalid
DTSTART:20261225T100000Z
DTEND:20261225T110000Z
RRULE:FREQ=MONTHLY;BYMONTH=12
SUMMARY:BYMONTH test
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('BYMONTH'));
  });

  test('unsupported ordinal BYDAY skips the event and emits a diagnostic', () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:ordinal-byday@example.invalid
DTSTART:20261214T100000Z
DTEND:20261214T110000Z
RRULE:FREQ=WEEKLY;BYDAY=2MO
SUMMARY:Ordinal BYDAY test
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('BYDAY=2MO'));
  });

  test('unsupported BYSETPOS recurrence skips the event and emits a diagnostic',
      () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:bysetpos@example.invalid
DTSTART:20261225T100000Z
DTEND:20261225T110000Z
RRULE:FREQ=MONTHLY;BYSETPOS=1
SUMMARY:BYSETPOS test
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('BYSETPOS'));
  });

  test(
      'unsupported BYYEARDAY recurrence skips the event and emits a diagnostic',
      () {
    const ics = '''
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Markday Test//EN
BEGIN:VEVENT
UID:byyearday@example.invalid
DTSTART:20261225T100000Z
DTEND:20261225T110000Z
RRULE:FREQ=MONTHLY;BYYEARDAY=100
SUMMARY:BYYEARDAY test
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('BYYEARDAY'));
  });

  test('folded lines and UTC values are parsed', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:utc@example.invalid
DTSTART:20261225T100000Z
DTEND:20261225T110000Z
SUMMARY:Folded
DESCRIPTION:One\\, two
  three
END:VEVENT
END:VCALENDAR
''';

    final event = parseIcsEvents(ics).single;
    expect(
      event.date,
      DateTime.utc(2026, 12, 25, 10).toLocal(),
    );
    expect(
      event.end,
      DateTime.utc(2026, 12, 25, 11).toLocal(),
    );
  });

  test('uses an embedded VTIMEZONE definition for custom TZIDs', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VTIMEZONE
TZID:Custom/UTCPlusTwo
BEGIN:STANDARD
DTSTART:19700101T000000
TZOFFSETFROM:+0200
TZOFFSETTO:+0200
END:STANDARD
END:VTIMEZONE
BEGIN:VEVENT
UID:custom-zone@example.invalid
DTSTART;TZID=Custom/UTCPlusTwo:20261225T100000
DTEND;TZID=Custom/UTCPlusTwo:20261225T110000
SUMMARY:Custom timezone event
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final event = result.events.single;

    expect(
      event.date,
      DateTime.utc(2026, 12, 25, 8).toLocal(),
    );
    expect(
      event.end,
      DateTime.utc(2026, 12, 25, 9).toLocal(),
    );
  });

  test('embedded VTIMEZONE handles daylight-saving transitions', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VTIMEZONE
TZID:Custom/Eastern
BEGIN:STANDARD
DTSTART:19701101T020000
TZOFFSETFROM:-0400
TZOFFSETTO:-0500
RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=1SU
END:STANDARD
BEGIN:DAYLIGHT
DTSTART:19700308T020000
TZOFFSETFROM:-0500
TZOFFSETTO:-0400
RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2SU
END:DAYLIGHT
END:VTIMEZONE
BEGIN:VEVENT
UID:summer@example.invalid
DTSTART;TZID=Custom/Eastern:20260701T100000
DTEND;TZID=Custom/Eastern:20260701T110000
SUMMARY:Summer event
END:VEVENT
BEGIN:VEVENT
UID:winter@example.invalid
DTSTART;TZID=Custom/Eastern:20270101T100000
DTEND;TZID=Custom/Eastern:20270101T110000
SUMMARY:Winter event
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(2));

    final summerEvent = result.events.firstWhere(
      (event) => event.title == 'Summer event',
    );

    final winterEvent = result.events.firstWhere(
      (event) => event.title == 'Winter event',
    );

    // Summer: UTC-04:00
    expect(
      summerEvent.date,
      DateTime.utc(2026, 7, 1, 14).toLocal(),
    );

    // Winter: UTC-05:00
    expect(
      winterEvent.date,
      DateTime.utc(2027, 1, 1, 15).toLocal(),
    );
  });

  test('Windows timezone IDs apply daylight-saving rules', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:windows-summer@example.invalid
DTSTART;TZID=Eastern Standard Time:20260701T100000
DTEND;TZID=Eastern Standard Time:20260701T110000
SUMMARY:Windows summer event
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(
      ics,
      timezoneResolver: (tzid, wallTime) {
        if (tzid != 'Eastern Standard Time') return null;

        // July is daylight-saving time in New York (UTC-4).
        return DateTime.utc(
          wallTime.year,
          wallTime.month,
          wallTime.day,
          wallTime.hour,
          wallTime.minute,
          wallTime.second,
        ).add(const Duration(hours: 4));
      },
    );

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final event = result.events.single;

    // Eastern Daylight Time: UTC-04:00
    expect(
      event.date,
      DateTime.utc(2026, 7, 1, 14).toLocal(),
    );

    expect(
      event.end,
      DateTime.utc(2026, 7, 1, 15).toLocal(),
    );
  });

  test('weekly recurrence preserves local time across DST transition', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VTIMEZONE
TZID:Custom/Eastern
BEGIN:STANDARD
DTSTART:19701101T020000
TZOFFSETFROM:-0400
TZOFFSETTO:-0500
RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=1SU
END:STANDARD
BEGIN:DAYLIGHT
DTSTART:19700308T020000
TZOFFSETFROM:-0500
TZOFFSETTO:-0400
RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2SU
END:DAYLIGHT
END:VTIMEZONE
BEGIN:VEVENT
UID:weekly-dst@example.invalid
DTSTART;TZID=Custom/Eastern:20260304T100000
DTEND;TZID=Custom/Eastern:20260304T110000
RRULE:FREQ=WEEKLY;COUNT=4
SUMMARY:Weekly DST event
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);

    expect(result.diagnostics, isEmpty);
    expect(result.events, hasLength(1));

    final event = result.events.single;

    expect(event.recurrence, isNotNull);

    final recurrence = event.recurrence!;

    expect(recurrence.count, 4);
    expect(recurrence.frequency, MarkdayFrequency.weekly);
    final occurrences = occurrencesBetween(
      event,
      DateTime(2026, 3, 1),
      DateTime(2026, 4, 1),
    ).toList();

    expect(occurrences, hasLength(4));

    expect(
      occurrences.map((date) => date.weekday),
      everyElement(DateTime.wednesday),
    );

    expect(
      occurrences.map(
        (date) =>
            '${date.toUtc().hour}:${date.toUtc().minute}:${date.toUtc().second}',
      ),
      ['15:0:0', '14:0:0', '14:0:0', '14:0:0'],
    );
  });

  test('malformed boundaries throw controlled parsing errors', () {
    expect(
      () => parseIcs('BEGIN:VCALENDAR\nBEGIN:VEVENT\nEND:VEVENT'),
      throwsA(isA<IcsParseException>()),
    );

    expect(
      () => parseIcs('BEGIN:VCALENDAR\nEND:VCALENDAR'),
      returnsNormally,
    );

    expect(
      parseIcs('BEGIN:VCALENDAR\nEND:VCALENDAR').events,
      isEmpty,
    );
  });

  test('unknown TZID skips that event and emits a diagnostic', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:unknown@example.invalid
DTSTART;TZID=Moon/Base:20261225T100000
SUMMARY:Unknown zone
END:VEVENT
END:VCALENDAR
''';

    final result = parseIcs(ics);
    expect(result.events, isEmpty);
    expect(result.diagnostics, hasLength(1));
    expect(result.diagnostics.single.message, contains('Unknown time zone'));
  });
}
