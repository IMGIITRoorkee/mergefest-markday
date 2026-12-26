import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

String _unfold(String ics) => ics.replaceAll('\r\n ', '');

String _extractUid(String ics, String summary) {
  final lines = _unfold(ics).split('\r\n');
  String? currentUid;
  for (final line in lines) {
    if (line.startsWith('UID:')) {
      currentUid = line.substring(4);
    } else if (line == 'SUMMARY:$summary' && currentUid != null) {
      return currentUid;
    }
  }
  throw StateError('UID not found for $summary');
}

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

    test('formats DTSTAMP and DTSTART in UTC and omits DTEND', () {
      final localEvent = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime(2026, 12, 18, 18, 30),
      );
      final expectedStartUtc = localEvent.date.toUtc();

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
      expect(ics.contains('DTEND:'), isFalse);
    });

    test('writes DTEND in UTC for an event with an end', () {
      final end = DateTime(2026, 12, 23, 17);
      final lines = eventsToIcs([
        MarkdayEvent(
          title: 'Hiring drive',
          date: DateTime.utc(2026, 12, 21, 9),
          end: DateTime.utc(2026, 12, 23, 17),
        ),
        MarkdayEvent(
          title: 'Local times',
          date: DateTime(2026, 12, 21, 9),
          end: end,
        ),
      ]).split('\r\n');

      final first = lines.indexOf('DTSTART:20261221T090000Z');
      expect(lines[first + 1], 'DTEND:20261223T170000Z');
      final ends = lines.where((line) => line.startsWith('DTEND:')).toList();
      expect(ends, hasLength(2));
      expect(DateTime.parse(ends.last.substring(6)), end.toUtc());
    });

    test('omits DTEND when the end is not after the start', () {
      final start = DateTime.utc(2026, 12, 21, 9);
      final ics = eventsToIcs([
        MarkdayEvent(title: 'Same time', date: start, end: start),
        MarkdayEvent(
          title: 'Backwards',
          date: start,
          end: DateTime.utc(2026, 12, 20),
        ),
      ]);
      expect(ics, isNot(contains('DTEND')));
    });

    test('keeps UID deterministic across exports and list insertions', () {
      final target = MarkdayEvent(
        title: 'Acme Corp online assessment',
        date: DateTime.utc(2026, 12, 16, 12, 30),
        description: 'HackerRank link in email',
      );
      final otherBefore = MarkdayEvent(
        title: 'Resume deadline',
        date: DateTime.utc(2026, 12, 12, 18, 29),
      );
      final otherAfter = MarkdayEvent(
        title: 'Hooli interviews',
        date: DateTime.utc(2027, 1, 10, 4, 0),
      );

      final firstExport = eventsToIcs(
        [target],
        now: DateTime.utc(2026, 12, 15, 8, 0),
      );
      final secondExport = eventsToIcs(
        [otherBefore, target, otherAfter],
        now: DateTime.utc(2026, 12, 16, 9, 30),
      );

      expect(
        _extractUid(secondExport, target.title),
        equals(_extractUid(firstExport, target.title)),
      );
    });

    test('produces fixed web-safe UID for a known event', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 18),
        description: 'Bring college ID',
      );

      final ics = eventsToIcs([event], now: DateTime.utc(2026, 12, 16));

      expect(
        _extractUid(ics, event.title),
        '20261218T180000Z-aa1888a9d97874b3@markday.imgiitroorkee.in',
      );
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

    test('exports an event URL as an ICS URL property', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 18),
        url: Uri.parse('https://example.com/assessment?id=42'),
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 15),
      );

      expect(
        _unfold(ics).split('\r\n'),
        contains('URL:https://example.com/assessment?id=42'),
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

    test('keeps UID stable when an event with an id is edited', () {
      final before = MarkdayEvent(
        id: '42',
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12, 30),
        end: DateTime.utc(2026, 12, 18, 14, 0),
        description: 'Room L-1',
      );
      final after = MarkdayEvent(
        id: '42',
        title: 'Online assessment (rescheduled)',
        date: DateTime.utc(2026, 12, 18, 13, 30),
        end: DateTime.utc(2026, 12, 18, 15, 0),
        description: 'Room L-2',
      );

      final beforeIcs = eventsToIcs([before], now: DateTime.utc(2026, 12, 16));
      final afterIcs = eventsToIcs([after], now: DateTime.utc(2026, 12, 16));

      expect(
        _extractUid(beforeIcs, before.title),
        '42@markday.imgiitroorkee.in',
      );
      expect(
        _extractUid(afterIcs, after.title),
        _extractUid(beforeIcs, before.title),
      );
    });

    test('uses custom uidDomain for events with an id', () {
      final event = MarkdayEvent(
        id: '42',
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12, 30),
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: 'placement.iitr.ac.in',
      );

      expect(_extractUid(ics, event.title), '42@placement.iitr.ac.in');
    });

    test('falls back to default uidDomain when empty', () {
      final event = MarkdayEvent(
        id: '42',
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12, 30),
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: '',
      );

      expect(_extractUid(ics, event.title), '42@markday.imgiitroorkee.in');
    });

    test('asserts uidDomain has no spaces or line breaks', () {
      final event = MarkdayEvent(
        id: '42',
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12, 30),
      );

      for (final invalid in [
        'placement iitr.ac.in',
        'placement.iitr.ac.in\n',
        'placement.iitr.ac.in\r\n',
      ]) {
        expect(
          () => eventsToIcs(
            [event],
            now: DateTime.utc(2026, 12, 16),
            uidDomain: invalid,
          ),
          throwsAssertionError,
        );
      }
    });

    test('percent-encodes special characters in id and folds long UIDs', () {
      const rawId = 'oa 42@round/1 — 日本語テスト日本語テスト';
      final event = MarkdayEvent(
        id: rawId,
        title: 'Encoded ID event',
        date: DateTime.utc(2026, 12, 18, 12, 30),
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: 'placement.iitr.ac.in',
      );

      final physicalLines = ics.split('\r\n')..removeLast();
      for (final line in physicalLines) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }

      expect(
        _extractUid(ics, event.title),
        '${Uri.encodeComponent(rawId)}@placement.iitr.ac.in',
      );
    });

    test('keeps legacy hash UID for null or empty id even with custom domain',
        () {
      final nullId = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 18),
        description: 'Bring college ID',
      );
      final emptyId = MarkdayEvent(
        id: '',
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 18),
        description: 'Bring college ID',
      );
      const expected =
          '20261218T180000Z-aa1888a9d97874b3@markday.imgiitroorkee.in';

      final nullIcs = eventsToIcs(
        [nullId],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: 'club.iitr.ac.in',
      );
      final emptyIcs = eventsToIcs(
        [emptyId],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: 'club.iitr.ac.in',
      );

      expect(_extractUid(nullIcs, nullId.title), expected);
      expect(_extractUid(emptyIcs, emptyId.title), expected);
    });

    test('uses id-based UID for recurring series and rescheduled occurrence',
        () {
      final original = DateTime.utc(2026, 12, 28, 9);
      final event = MarkdayEvent(
        id: 'mock-interview-7',
        title: 'Mock interview',
        date: DateTime.utc(2026, 12, 21, 9),
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          count: 3,
          rescheduled: {original: DateTime.utc(2027, 1, 2, 14)},
        ),
      );

      final ics = eventsToIcs(
        [event],
        now: DateTime.utc(2026, 12, 16),
        uidDomain: 'placement.iitr.ac.in',
      );
      final uids = _unfold(ics)
          .split('\r\n')
          .where((line) => line.startsWith('UID:'))
          .toList();

      expect(uids, [
        'UID:mock-interview-7@placement.iitr.ac.in',
        'UID:mock-interview-7@placement.iitr.ac.in',
      ]);
    });
  });
}
