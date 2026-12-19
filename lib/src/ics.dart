import 'dart:convert';

import 'markday_event.dart';

/// Serializes [events] into an RFC 5545 compliant iCalendar (`.ics`) string.
///
/// An event with a [MarkdayEvent.end] after its start gets a `DTEND`.
/// Recurring events currently export only their first date.
String eventsToIcs(
  List<MarkdayEvent> events, {
  DateTime? now,
  String prodId = '-//IMG IIT Roorkee//markday//EN',
}) {
  final stamp = (now ?? DateTime.now()).toUtc();
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    _foldLine('PRODID:${_escapeText(prodId)}'),
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
  ];

  for (final event in events) {
    final startUtc = event.date.toUtc();

    lines.add('BEGIN:VEVENT');
    lines.add(_foldLine('UID:${_buildUid(event)}'));
    lines.add('DTSTAMP:${_formatUtc(stamp)}');
    if (event.isAllDay) {
      // DTEND is the day after, as the end is not included.
      final date = event.date;
      final next = DateTime.utc(date.year, date.month, date.day + 1);
      lines.add('DTSTART;VALUE=DATE:${_formatDate(date)}');
      lines.add('DTEND;VALUE=DATE:${_formatDate(next)}');
    } else {
      lines.add('DTSTART:${_formatUtc(startUtc)}');
    lines.add('DTSTART:${_formatUtc(startUtc)}');
    final end = event.end;
    if (end != null && end.isAfter(event.date)) {
      lines.add('DTEND:${_formatUtc(end)}');
    }
    lines.add(_foldLine('SUMMARY:${_escapeText(event.title)}'));

    final description = event.description;
    if (description != null && description.isNotEmpty) {
      lines.add(_foldLine('DESCRIPTION:${_escapeText(description)}'));
    }

    lines.add('END:VEVENT');
  }

  lines.add('END:VCALENDAR');
  return '${lines.join('\r\n')}\r\n';
}

String _buildUid(MarkdayEvent event) {
  final startUtc = event.date.toUtc();
  // An all-day event keeps the same UID in every time zone.
  final start = event.isAllDay ? _formatDate(event.date) : _formatUtc(startUtc);
  final key = event.isAllDay ? start : '${startUtc.millisecondsSinceEpoch}';
  final payload = '${event.title}\x00$key\x00${event.description ?? ''}';
  final h1 = _fnv1a32(payload, 0x811c9dc5);
  final h2 = _fnv1a32(payload, 0x010003);
  final hex =
      '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  return '$start-$hex@markday.imgiitroorkee.in';
}

int _fnv1a32(String input, int offsetBasis) {
  var hash = offsetBasis;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    hash = (hash * 0x010003).toUnsigned(32);
  }
  return hash.toUnsigned(32);
}

String _formatDate(DateTime date) => '${date.year.toString().padLeft(4, '0')}'
    '${date.month.toString().padLeft(2, '0')}'
    '${date.day.toString().padLeft(2, '0')}';

String _formatUtc(DateTime utc) {
  final d = utc.toUtc();
  final year = d.year.toString().padLeft(4, '0');
  final month = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  final hour = d.hour.toString().padLeft(2, '0');
  final minute = d.minute.toString().padLeft(2, '0');
  final second = d.second.toString().padLeft(2, '0');
  return '$year$month${day}T$hour$minute${second}Z';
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
