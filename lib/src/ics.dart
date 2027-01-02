import 'dart:convert';

import 'date_utils.dart';
import 'markday_event.dart';
import 'markday_recurrence.dart';
import 'recurrence.dart';

const _defaultUidDomain = 'markday.imgiitroorkee.in';

/// Serializes [events] into an RFC 5545 compliant iCalendar (`.ics`) string.
///
/// Local series use floating times. UTC series and one-off events use UTC.
/// An event with a [MarkdayEvent.end] after its start gets a `DTEND`.
/// Deadlines ([MarkdayEvent.isDeadline]) omit `DTEND` and add
/// `CATEGORIES:DEADLINE`.
/// Each moved occurrence shares its series' `UID` and identifies the
/// original start with `RECURRENCE-ID`.
///
/// Events with a non-empty [MarkdayEvent.id] use `<encoded id>@<uidDomain>`
/// as their `UID`, so edits keep the same `UID`. Apps should pass their own
/// [uidDomain] to avoid collisions when calendars import feeds from multiple
/// apps. Events without an `id` keep the legacy hash-based `UID` at
/// `markday.imgiitroorkee.in`.
String eventsToIcs(
  List<MarkdayEvent> events, {
  DateTime? now,
  String prodId = '-//IMG IIT Roorkee//markday//EN',
  String uidDomain = _defaultUidDomain,
}) {
  assert(
    !RegExp(r'\s').hasMatch(uidDomain),
    'uidDomain must not contain spaces or line breaks.',
  );
  final stamp = (now ?? DateTime.now()).toUtc();
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    _foldLine('PRODID:${_escapeText(prodId)}'),
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
  ];

  for (final event in events) {
    final header = [
      'BEGIN:VEVENT',
      _foldLine('UID:${_buildUid(event, uidDomain)}'),
      'DTSTAMP:${_formatUtc(stamp)}',
    ];
    final description = event.description;
    final url = event.url;
    final footer = [
      _foldLine('SUMMARY:${_escapeText(event.title)}'),
      if (event.isDeadline) 'CATEGORIES:DEADLINE',
      if (description != null && description.isNotEmpty)
        _foldLine('DESCRIPTION:${_escapeText(description)}'),
      if (url != null) _foldLine('URL:$url'),
      'END:VEVENT',
    ];
    lines.addAll(header);
    final rule = event.recurrence;
    final end = event.isDeadline ? null : event.end;
    if (rule == null) {
      if (event.isAllDay) {
        lines.add('DTSTART;VALUE=DATE:${_formatDateOnly(event.date)}');
        final endExclusive =
            dayFromNumber(lastCoveredDayNumber(event.date, end) + 1);
        lines.add('DTEND;VALUE=DATE:${_formatDateOnly(endExclusive)}');
      } else {
        lines.add('DTSTART:${_formatUtc(event.date)}');
        if (end != null && end.isAfter(event.date)) {
          lines.add('DTEND:${_formatUtc(end)}');
        }
      }
    } else {
      lines.addAll(_seriesLines(event, rule));
    }
    lines.addAll(footer);

    if (rule == null) continue;
    for (final move in rule.rescheduled.entries) {
      final original = move.key;
      final start = move.value;
      if (original == start || !isScheduledStart(event, original)) continue;
      final movedEnd = occurrenceEnd(event, start);
      if (event.isAllDay) {
        final endExclusive =
            dayFromNumber(lastCoveredDayNumber(start, movedEnd) + 1);
        lines.addAll([
          ...header,
          'RECURRENCE-ID;VALUE=DATE:${_formatDateOnly(original)}',
          'DTSTART;VALUE=DATE:${_formatDateOnly(start)}',
          'DTEND;VALUE=DATE:${_formatDateOnly(endExclusive)}',
          ...footer,
        ]);
      } else {
        lines.addAll([
          ...header,
          'RECURRENCE-ID:${_formatDateTime(original, original)}',
          'DTSTART:${_formatDateTime(start, start)}',
          if (movedEnd != null) 'DTEND:${_formatEnd(movedEnd, start)}',
          ...footer,
        ]);
      }
    }
  }

  lines.add('END:VCALENDAR');
  return '${lines.join('\r\n')}\r\n';
}

Iterable<String> _seriesLines(
  MarkdayEvent event,
  MarkdayRecurrence rule,
) sync* {
  final start = event.date;
  final first = firstRuleDate(start, rule);
  final firstStart = first ?? start;
  final end = scheduledEnd(event, firstStart);
  if (event.isAllDay) {
    yield 'DTSTART;VALUE=DATE:${_formatDateOnly(firstStart)}';
    final endExclusive =
        dayFromNumber(lastCoveredDayNumber(firstStart, end) + 1);
    yield 'DTEND;VALUE=DATE:${_formatDateOnly(endExclusive)}';
  } else {
    yield 'DTSTART:${_formatDateTime(firstStart, start)}';
    if (end != null) yield 'DTEND:${_formatEnd(end, start)}';
  }
  if (first != null) {
    final extraStart = !isSameDay(first, start);
    const names = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
    final weekdays = rule.weekdays.toList()..sort();
    final monthDays = rule.monthDays.toList()..sort();
    final parts = [
      'FREQ=${rule.frequency.name.toUpperCase()}',
      if (rule.interval != 1) 'INTERVAL=${rule.interval}',
      if (weekdays.isNotEmpty)
        'BYDAY=${weekdays.map((day) => names[day - 1]).join(',')}',
      if (monthDays.isNotEmpty) 'BYMONTHDAY=${monthDays.join(',')}',
      if (rule.count case final count?)
        'COUNT=${extraStart ? count - 1 : count}',
      if (rule.until case final until?)
        'UNTIL=${event.isAllDay ? _formatDateOnly(until) : _formatDateTime(until, start)}',
    ];
    yield _foldLine('RRULE:${parts.join(';')}');
    // The original date consumes one occurrence even when it is skipped.
    if (extraStart) {
      yield event.isAllDay
          ? 'RDATE;VALUE=DATE:${_formatDateOnly(start)}'
          : 'RDATE:${_formatDateTime(start, start)}';
    }
  }
  if (rule.skipDates.isNotEmpty) {
    final dates = {
      for (final day in rule.skipDates)
        event.isAllDay ? _formatDateOnly(day) : _formatDateTime(day, start),
    }.toList()
      ..sort();
    yield _foldLine(
        '${event.isAllDay ? 'EXDATE;VALUE=DATE' : 'EXDATE'}:${dates.join(',')}');
  }
}

String _buildUid(MarkdayEvent event, String uidDomain) {
  final id = event.id;
  if (id != null && id.isNotEmpty) {
    final domain = uidDomain.isEmpty ? _defaultUidDomain : uidDomain;
    return '${Uri.encodeComponent(id)}@$domain';
  }
  final startUtc = event.date.toUtc();
  final start =
      event.isAllDay ? _formatDateOnly(event.date) : _formatUtc(startUtc);
  final keyStamp =
      event.isAllDay ? start : '${startUtc.millisecondsSinceEpoch}';
  final payload = '${event.title}\x00$keyStamp\x00${event.description ?? ''}';
  final h1 = _fnv1a32(payload, 0x811c9dc5);
  final h2 = _fnv1a32(payload, 0x010003);
  final hex =
      '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  return '$start-$hex@$_defaultUidDomain';
}

int _fnv1a32(String input, int offsetBasis) {
  var hash = offsetBasis;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    hash = (hash * 0x010003).toUnsigned(32);
  }
  return hash.toUnsigned(32);
}

String _formatEnd(DateTime end, DateTime start) {
  final date = start.isUtc ? end.toUtc() : end.toLocal();
  return _formatDateTime(date, date);
}

String _formatDateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

String _formatUtc(DateTime date) {
  final utc = date.toUtc();
  return _formatDateTime(utc, utc);
}

// Keep calendar fields separate so constructing a local DateTime in a DST
// gap cannot shift the series' intended time.
String _formatDateTime(DateTime d, DateTime time) {
  final year = d.year.toString().padLeft(4, '0');
  final month = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  final second = time.second.toString().padLeft(2, '0');
  return '$year$month${day}T$hour$minute$second${time.isUtc ? 'Z' : ''}';
}

String _escapeText(String value) {
  return value
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\r', r'\n')
      .replaceAll('\n', r'\n');
}

String _foldLine(String line) {
  const maxOctets = 75;
  if (utf8.encode(line).length <= maxOctets) {
    return line;
  }

  final out = StringBuffer();
  var currentOctets = 0;

  for (final rune in line.runes) {
    final char = String.fromCharCode(rune);
    final charOctets = utf8.encode(char).length;

    if (currentOctets + charOctets > maxOctets) {
      out.write('\r\n ');
      currentOctets = 1;
    }

    out.write(char);
    currentOctets += charOctets;
  }

  return out.toString();
}
