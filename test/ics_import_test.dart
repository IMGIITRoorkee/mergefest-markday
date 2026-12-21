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
    expect(moved.date, DateTime(2027, 1, 14, 15));
    expect(moved.end, DateTime(2027, 1, 14, 16));
  });

  test('Outlook fixture parses folded text and reports unsupported YEARLY', () {
    final result = parseIcs(fixture('outlook-sanitized.ics'));

    final timed = result.events
        .singleWhere((event) => event.title == 'Outlook timed test');
    expect(timed.date, DateTime(2026, 12, 23, 9));
    expect(timed.end, DateTime(2026, 12, 23, 10, 30));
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
    expect(event.date, DateTime.utc(2026, 12, 25, 10));
    expect(event.end, DateTime.utc(2026, 12, 25, 11));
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
