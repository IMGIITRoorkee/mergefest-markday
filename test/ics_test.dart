import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

String _unfold(String ics) => ics.replaceAll('\r\n ', '');

void main() {
  group('eventsToIcs', () {
    test('produces valid VCALENDAR wrapper with CRLF line endings', () {
      final ics = eventsToIcs(
        const [],
        now: DateTime.utc(2026, 12, 15, 8, 0),
      );

      expect(ics.endsWith('\r\n'), isTrue);
      final lines = ics.split('\r\n')..removeLast();
      expect(lines.first, 'BEGIN:VCALENDAR');
      expect(lines, contains('VERSION:2.0'));
      expect(lines, contains('CALSCALE:GREGORIAN'));
      expect(lines, contains('METHOD:PUBLISH'));
      expect(lines.last, 'END:VCALENDAR');
    });

    test('formats DTSTAMP, DTSTART, and DTEND in UTC', () {
      final localEvent = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime(2026, 12, 18, 18, 30),
      );
      final expectedStartUtc = localEvent.date.toUtc();
      final expectedEndUtc = expectedStartUtc.add(const Duration(hours: 1));

      String fmt(DateTime d) => '${d.year.toString().padLeft(4, '0')}'
          '${d.month.toString().padLeft(2, '0')}'
          '${d.day.toString().padLeft(2, '0')}T'
          '${d.hour.toString().padLeft(2, '0')}'
          '${d.minute.toString().padLeft(2, '0')}'
          '${d.second.toString().padLeft(2, '0')}Z';

      final ics = eventsToIcs(
        [localEvent],
        now: DateTime.utc(2026, 12, 15, 7, 55),
      );
      final lines = _unfold(ics).split('\r\n');

      expect(lines, contains('DTSTAMP:20261215T075500Z'));
      expect(lines, contains('DTSTART:${fmt(expectedStartUtc)}'));
      expect(lines, contains('DTEND:${fmt(expectedEndUtc)}'));
    });

    test('escapes backslashes, commas, semicolons, and line breaks', () {
      final event = MarkdayEvent(
        title: r'Round 1, Coding; Track\A' '\n' 'Batch 2',
        date: DateTime.utc(2026, 12, 20, 10, 0),
        description: 'Bring ID, laptop; resume\r\nRoom L-1\nBlock B',
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 15, 8, 0),
      );
      final lines = _unfold(ics).split('\r\n');

      expect(
        lines,
        contains(r'SUMMARY:Round 1\, Coding\; Track\\A\nBatch 2'),
      );
      expect(
        lines,
        contains(r'DESCRIPTION:Bring ID\, laptop\; resume\nRoom L-1\nBlock B'),
      );
    });

    test('folds lines longer than 75 octets without splitting UTF-8 sequences',
        () {
      final longTitle = 'A' * 120;
      final utf8Title = 'Placement — ${'日本語テスト' * 10}';

      final ics = eventsToIcs(
        [
          MarkdayEvent(
            title: longTitle,
            date: DateTime.utc(2026, 12, 21, 9, 0),
            description: utf8Title,
          ),
        ],
        now: DateTime.utc(2026, 12, 15, 8, 0),
      );

      final physicalLines = ics.split('\r\n')..removeLast();
      for (final line in physicalLines) {
        expect(
          utf8.encode(line).length,
          lessThanOrEqualTo(75),
          reason: 'Line exceeded 75 octets: $line',
        );
      }

      final unfoldedLines = _unfold(ics).split('\r\n');
      expect(unfoldedLines, contains('SUMMARY:$longTitle'));
      expect(unfoldedLines, contains('DESCRIPTION:$utf8Title'));
    });

    test('omits DESCRIPTION when null or empty', () {
      final ics = eventsToIcs(
        [
          MarkdayEvent(
            title: 'Pre-placement talk',
            date: DateTime.utc(2026, 12, 22, 16, 0),
          ),
          MarkdayEvent(
            title: 'Resume deadline',
            date: DateTime.utc(2026, 12, 23, 23, 59),
            description: '',
          ),
        ],
        now: DateTime.utc(2026, 12, 15, 8, 0),
      );

      expect(ics.contains('DESCRIPTION:'), isFalse);
    });
  });
}
