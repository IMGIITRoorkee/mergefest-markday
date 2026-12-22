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
    expect(result.events, hasLength(4));
    expect(
      result.events.map((event) => event.title),
      containsAll([
        'Test holiday',
        'Weekly test',
        'Moving interview',
        'Moved interview',
      ]),
    );

    final holiday =
        result.events.singleWhere((event) => event.title == 'Test holiday');
    expect(holiday.date, DateTime(2026, 12, 25));
    expect(holiday.end, DateTime(2026, 12, 27));
    expect(
        holiday.description, 'Line one, with comma; and semicolon\nLine two');

    final weekly =
        result.events.singleWhere((event) => event.title == 'Weekly test');
    expect(weekly.recurrence, isNotNull);
    expect(weekly.recurrence!.frequency, MarkdayFrequency.weekly);
    expect(weekly.recurrence!.count, 5);
    expect(weekly.recurrence!.weekdays, {DateTime.tuesday});
    expect(
      weekly.recurrence!.skipDates,
      contains(DateTime(2026, 12, 29)),
    );

    final moved =
        result.events.singleWhere((event) => event.title == 'Moved interview');
    expect(
      moved.date,
      DateTime.utc(2027, 1, 14, 9, 30).toLocal(),
    );
    expect(
      moved.end,
      DateTime.utc(2027, 1, 14, 10, 30).toLocal(),
    );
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

    final result = parseIcs(ics);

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
        (date) => '${date.hour}:${date.minute}:${date.second}',
      ),
      everyElement(
        '${event.date.hour}:${event.date.minute}:${event.date.second}',
      ),
    );
  });

  test('malformed boundaries throw controlled parsing errors', () {
    expect(
      () => parseIcs('BEGIN:VCALENDAR\nBEGIN:VEVENT\nEND:VEVENT'),
      throwsA(isA<IcsParseException>()),
    );
    expect(
      () => parseIcs('BEGIN:VCALENDAR\nEND:VCALENDAR'),
      throwsA(isA<IcsParseException>()),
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
