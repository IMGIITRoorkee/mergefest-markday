import 'dart:convert';

import 'markday_event.dart';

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

  for (var i = 0; i < events.length; i++) {
    final event = events[i];
    final startUtc = event.date.toUtc();
    final endUtc = startUtc.add(const Duration(hours: 1));

    lines.add('BEGIN:VEVENT');
    lines.add(_foldLine('UID:${_buildUid(event, i)}'));
    lines.add('DTSTAMP:${_formatUtc(stamp)}');
    lines.add('DTSTART:${_formatUtc(startUtc)}');
    lines.add('DTEND:${_formatUtc(endUtc)}');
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

String _buildUid(MarkdayEvent event, int index) {
  final start = _formatUtc(event.date.toUtc());
  final hash = Object.hash(
    event.title,
    event.date.toUtc().millisecondsSinceEpoch,
    event.description,
    index,
  ).toUnsigned(32).toRadixString(16);
  return '$start-$index-$hash@markday.imgiitroorkee.in';
}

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
