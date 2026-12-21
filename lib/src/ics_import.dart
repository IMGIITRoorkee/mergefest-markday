import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'markday_event.dart';
import 'markday_recurrence.dart';
import 'rrule.dart';

class IcsParseDiagnostic {
  const IcsParseDiagnostic(this.message, {this.uid});

  final String message;
  final String? uid;
}

class IcsParseException implements Exception {
  const IcsParseException(this.message);

  final String message;

  @override
  String toString() => 'IcsParseException: $message';
}

class IcsParseResult {
  const IcsParseResult(this.events, this.diagnostics);

  final List<MarkdayEvent> events;
  final List<IcsParseDiagnostic> diagnostics;
}

List<MarkdayEvent> parseIcsEvents(String source) => parseIcs(source).events;

IcsParseResult parseIcs(String source) {
  final lines = _unfold(source);
  final upperLines = lines.map((line) => line.toUpperCase()).toSet();
  if (!upperLines.contains('BEGIN:VCALENDAR') ||
      !upperLines.contains('END:VCALENDAR')) {
    throw const IcsParseException(
      'Malformed iCalendar: missing VCALENDAR boundaries.',
    );
  }

  final declaredTimezones = _declaredTimezones(lines);
  final events = <MarkdayEvent>[];
  final diagnostics = <IcsParseDiagnostic>[];
  final rawEvents = <_IcsEvent>[];

  var inEvent = false;
  var eventLines = <String>[];
  for (final line in lines) {
    final structure = line.toUpperCase();
    if (structure == 'BEGIN:VEVENT') {
      if (inEvent) {
        throw const IcsParseException(
          'Malformed iCalendar: nested VEVENT component.',
        );
      }
      inEvent = true;
      eventLines = [];
    } else if (structure == 'END:VEVENT') {
      if (!inEvent) {
        throw const IcsParseException(
          'Malformed iCalendar: unexpected END:VEVENT.',
        );
      }
      rawEvents.add(_IcsEvent(eventLines));
      inEvent = false;
    } else if (inEvent) {
      eventLines.add(line);
    }
  }
  if (inEvent) {
    throw const IcsParseException(
      'Malformed iCalendar: missing END:VEVENT.',
    );
  }
  if (rawEvents.isEmpty) {
    throw const IcsParseException(
      'The iCalendar contains no VEVENT components.',
    );
  }

  tzdata.initializeTimeZones();
  final bases = <String, _IcsEvent>{};
  final exceptions = <String, List<_IcsEvent>>{};

  for (final raw in rawEvents) {
    final status = raw.property('STATUS')?.value.toUpperCase();
    if (status == 'CANCELLED') continue;

    final uid = raw.property('UID')?.value.trim();
    if (raw.property('RECURRENCE-ID') != null) {
      if (uid != null) exceptions.putIfAbsent(uid, () => []).add(raw);
      continue;
    }
    if (uid != null) bases[uid] = raw;
  }

  for (final raw in rawEvents) {
    final uid = raw.property('UID')?.value.trim();
    if (raw.property('RECURRENCE-ID') != null) continue;
    if (uid != null &&
        (raw.property('STATUS')?.value.toUpperCase() == 'CANCELLED')) {
      continue;
    }

    try {
      final event = _parseBaseEvent(
        raw,
        exceptions: uid == null ? null : exceptions[uid],
        declaredTimezones: declaredTimezones,
        diagnostics: diagnostics,
      );
      if (event != null) events.add(event);
    } on IcsParseException catch (error) {
      diagnostics.add(IcsParseDiagnostic(error.message, uid: uid));
    } on UnsupportedError catch (error) {
      diagnostics.add(IcsParseDiagnostic(
        error.message?.toString() ?? 'Unsupported iCalendar recurrence.',
        uid: uid,
      ));
    } on FormatException catch (error) {
      diagnostics.add(IcsParseDiagnostic(
        error.message.toString(),
        uid: uid,
      ));
    }
  }

  for (final raw in rawEvents) {
    final recurrenceId = raw.property('RECURRENCE-ID');
    if (recurrenceId == null) continue;
    final status = raw.property('STATUS')?.value.toUpperCase();
    if (status == 'CANCELLED') continue;
    try {
      final movedProperty = raw.property('DTSTART');
      if (movedProperty == null) continue;
      final moved = _parseDate(movedProperty, declaredTimezones).value;
      final base = raw.property('UID')?.value.trim();
      final original = base == null ? null : bases[base];
      final baseEnd = original == null
          ? null
          : _parseEnd(
              original,
              _parseDate(
                original.property('DTSTART')!,
                declaredTimezones,
              ).value,
              declaredTimezones);
      final movedEnd = _parseEnd(raw, moved, declaredTimezones) ??
          (baseEnd == null
              ? null
              : moved.add(baseEnd.difference(
                  _parseDate(
                    original!.property('DTSTART')!,
                    declaredTimezones,
                  ).value,
                )));
      events.add(MarkdayEvent(
        title: raw.property('SUMMARY')?.text ??
            original?.property('SUMMARY')?.text ??
            'Untitled event',
        date: moved,
        end: movedEnd,
        description: raw.property('DESCRIPTION')?.text ??
            original?.property('DESCRIPTION')?.text,
      ));
    } on IcsParseException catch (error) {
      diagnostics.add(IcsParseDiagnostic(
        error.message,
        uid: raw.property('UID')?.value.trim(),
      ));
    }
  }

  return IcsParseResult(
      List.unmodifiable(events), List.unmodifiable(diagnostics));
}

MarkdayEvent? _parseBaseEvent(
  _IcsEvent raw, {
  required List<_IcsEvent>? exceptions,
  required Set<String> declaredTimezones,
  required List<IcsParseDiagnostic> diagnostics,
}) {
  final startProperty = raw.property('DTSTART');
  if (startProperty == null) {
    throw const IcsParseException(
      'VEVENT is missing DTSTART.',
    );
  }

  final uid = raw.property('UID')?.value.trim();
  final start = _parseDate(startProperty, declaredTimezones);
  final ruleProperty = raw.property('RRULE');
  MarkdayRecurrence? recurrence;
  if (ruleProperty != null) {
    try {
      recurrence = parseRRule(ruleProperty.value, start.value);
    } on UnsupportedError {
      throw UnsupportedError(
        'Unsupported RRULE "${ruleProperty.value}"; the base event was skipped.',
      );
    } on FormatException catch (error) {
      throw IcsParseException('Invalid RRULE: ${error.message}');
    }
  }

  var end = _parseEnd(raw, start.value, declaredTimezones);
  if (start.isDate && end != null) {
    end = end;
  }

  final skipDates = <DateTime>{};
  for (final exdate in raw.propertiesNamed('EXDATE')) {
    for (final value in exdate.value.split(',')) {
      if (value.trim().isEmpty) continue;
      try {
        final excluded = _parseDateValue(
          value.trim(),
          exdate.params,
          declaredTimezones,
        );
        skipDates.add(DateTime(
          excluded.value.year,
          excluded.value.month,
          excluded.value.day,
        ));
      } on IcsParseException catch (_) {
        diagnostics.add(IcsParseDiagnostic(
          'Invalid EXDATE value "$value" was ignored.',
          uid: uid,
        ));
      }
    }
  }

  if (exceptions != null) {
    for (final exception in exceptions) {
      final recurrenceId = exception.property('RECURRENCE-ID');
      if (recurrenceId == null) continue;
      try {
        final original = _parseDate(recurrenceId, declaredTimezones);
        skipDates.add(
          DateTime(
              original.value.year, original.value.month, original.value.day),
        );
      } on IcsParseException catch (_) {
        diagnostics.add(IcsParseDiagnostic(
          'Invalid RECURRENCE-ID was ignored.',
          uid: uid,
        ));
      }
    }
  }

  if (recurrence != null) {
    recurrence = recurrence.copyWith(skipDates: skipDates);
  }

  final event = MarkdayEvent(
    title: raw.property('SUMMARY')?.text ?? 'Untitled event',
    date: start.value,
    end: end,
    description: raw.property('DESCRIPTION')?.text,
    recurrence: recurrence,
  );

  return event;
}

List<String> _unfold(String source) {
  final normalized = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final physical = normalized.split('\n');
  final result = <String>[];
  for (final line in physical) {
    if ((line.startsWith(' ') || line.startsWith('\t')) && result.isNotEmpty) {
      result[result.length - 1] += line.substring(1);
    } else if (line.isNotEmpty) {
      result.add(line);
    }
  }
  return result;
}

Set<String> _declaredTimezones(List<String> lines) {
  final ids = <String>{};
  var inTimezone = false;
  for (final line in lines) {
    final structure = line.toUpperCase();
    if (structure == 'BEGIN:VTIMEZONE') {
      inTimezone = true;
    } else if (structure == 'END:VTIMEZONE') {
      inTimezone = false;
    } else if (inTimezone) {
      final property = _IcsProperty.parse(line);
      if (property?.name == 'TZID') {
        ids.add(property!.value);
      }
    }
  }
  return ids;
}

class _IcsEvent {
  _IcsEvent(List<String> lines)
      : properties = [
          for (final line in lines)
            if (_IcsProperty.parse(line) case final property?) property,
        ];

  final List<_IcsProperty> properties;

  _IcsProperty? property(String name) {
    for (final item in properties) {
      if (item.name == name) return item;
    }
    return null;
  }

  Iterable<_IcsProperty> propertiesNamed(String name) =>
      properties.where((item) => item.name == name);

  Iterable<_IcsProperty> propertiesOf(String name) => propertiesNamed(name);

  Iterable<_IcsProperty> get exdates => propertiesNamed('EXDATE');
}

class _IcsProperty {
  const _IcsProperty(this.name, this.params, this.value);

  final String name;
  final Map<String, String> params;
  final String value;

  String get text => _decodeText(value);

  static _IcsProperty? parse(String line) {
    final colon = line.indexOf(':');
    if (colon < 1) return null;
    final left = line.substring(0, colon);
    final value = line.substring(colon + 1);
    final parts = left.split(';');
    final name = parts.first.toUpperCase();
    final params = <String, String>{};
    for (final part in parts.skip(1)) {
      final equals = part.indexOf('=');
      if (equals < 1) continue;
      var parameterValue = part.substring(equals + 1);
      if (parameterValue.startsWith('"') && parameterValue.endsWith('"')) {
        parameterValue = parameterValue.substring(1, parameterValue.length - 1);
      }
      params[part.substring(0, equals).toUpperCase()] = parameterValue;
    }
    return _IcsProperty(name, params, value);
  }
}

class _IcsDate {
  const _IcsDate(this.value, this.isDate);

  final DateTime value;
  final bool isDate;
}

_IcsDate _parseDate(
  _IcsProperty property,
  Set<String> declaredTimezones,
) {
  return _parseDateValue(property.value, property.params, declaredTimezones);
}

_IcsDate _parseDateValue(
  String value,
  Map<String, String> params,
  Set<String> declaredTimezones,
) {
  final isDate =
      params['VALUE'] == 'DATE' || (value.length == 8 && !value.contains('T'));
  if (isDate) {
    if (!RegExp(r'^\d{8}$').hasMatch(value)) {
      throw IcsParseException('Invalid date "$value".');
    }
    final year = int.parse(value.substring(0, 4));
    final month = int.parse(value.substring(4, 6));
    final day = int.parse(value.substring(6, 8));
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      throw IcsParseException('Invalid date "$value".');
    }
    return _IcsDate(date, true);
  }

  final match = RegExp(
    r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z)?$',
  ).firstMatch(value);
  if (match == null) {
    throw IcsParseException('Invalid date-time "$value".');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final hour = int.parse(match.group(4)!);
  final minute = int.parse(match.group(5)!);
  final second = int.parse(match.group(6)!);
  if (hour > 23 || minute > 59 || second > 59) {
    throw IcsParseException('Invalid date-time "$value".');
  }
  final check = DateTime(year, month, day);
  if (check.year != year || check.month != month || check.day != day) {
    throw IcsParseException('Invalid date-time "$value".');
  }

  if (match.group(7) == 'Z') {
    final utc = DateTime.utc(year, month, day, hour, minute, second);
    return _IcsDate(utc, false);
  }

  final tzid = params['TZID'];
  if (tzid != null) {
    final normalized = tzid.trim();
    if (!declaredTimezones.contains(normalized)) {
      try {
        tz.getLocation(normalized);
      } catch (_) {
        throw IcsParseException(
          'Unknown time zone "$normalized" for "$value".',
        );
      }
    }
  }
  return _IcsDate(
    DateTime(year, month, day, hour, minute, second),
    false,
  );
}

DateTime? _parseEnd(
  _IcsEvent raw,
  DateTime start,
  Set<String> declaredTimezones,
) {
  final dtEnd = raw.property('DTEND');
  if (dtEnd != null) {
    return _parseDate(dtEnd, declaredTimezones).value;
  }
  final duration = raw.property('DURATION');
  if (duration == null) return null;
  final parsed = _parseDuration(duration.value);
  if (parsed == null) {
    throw IcsParseException('Invalid DURATION "${duration.value}".');
  }
  return start.add(parsed);
}

Duration? _parseDuration(String value) {
  final match = RegExp(
    r'^P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(value.toUpperCase());
  if (match == null || value.toUpperCase() == 'P') {
    return null;
  }
  int field(int group) => int.tryParse(match.group(group) ?? '') ?? 0;
  final days = field(1) * 7 + field(2);
  return Duration(
    days: days,
    hours: field(3),
    minutes: field(4),
    seconds: field(5),
  );
}

String _decodeText(String value) {
  final buffer = StringBuffer();
  for (var i = 0; i < value.length; i++) {
    if (value[i] == r'\' && i + 1 < value.length) {
      i++;
      switch (value[i]) {
        case 'n':
        case 'N':
          buffer.write('\n');
          break;
        case ',':
          buffer.write(',');
          break;
        case ';':
          buffer.write(';');
          break;
        case r'\':
          buffer.write(r'\');
          break;
        default:
          buffer.write(value[i]);
      }
    } else {
      buffer.write(value[i]);
    }
  }
  return buffer.toString();
}
