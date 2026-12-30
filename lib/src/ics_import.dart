import 'markday_event.dart';
import 'markday_recurrence.dart';
import 'rrule.dart';

/// Describes an issue encountered while importing an iCalendar event.
///
/// The event identified by [uid] may have been skipped or imported with
/// reduced functionality, depending on the issue.
class IcsParseDiagnostic {
  /// Creates a diagnostic with an optional event [uid].
  const IcsParseDiagnostic(this.message, {this.uid});

  /// A human-readable description of the issue.
  final String message;

  /// The UID of the affected event, if available.
  final String? uid;
}

/// An exception thrown when the iCalendar document cannot be parsed.
///
/// Individual event errors are generally reported through
/// [IcsParseResult.diagnostics] instead.
class IcsParseException implements Exception {
  /// Creates an exception with the given [message].
  const IcsParseException(this.message);

  /// A human-readable description of the parsing error.
  final String message;

  @override
  String toString() => 'IcsParseException: $message';
}

/// The result of importing an iCalendar document.
class IcsParseResult {
  /// Creates a result containing imported [events] and [diagnostics].
  const IcsParseResult(this.events, this.diagnostics);

  /// Events successfully imported from the document.
  final List<MarkdayEvent> events;

  /// Issues encountered while importing individual events.
  ///
  /// An empty list means no individual event issues were reported.
  final List<IcsParseDiagnostic> diagnostics;
}

/// Resolves a time zone ID that cannot be resolved from an embedded VTIMEZONE.
///
/// [tzid] is the time zone identifier from the iCalendar file.
/// [wallTime] is the original date and time in that time zone.
///
/// Return the corresponding UTC date and time, or null if the time zone
/// cannot be resolved. Embedded VTIMEZONE definitions are checked first.
typedef IcsTimezoneResolver = DateTime? Function(
  String tzid,
  DateTime wallTime,
);

/// Imports events from an iCalendar document.
///
/// [source] must contain an iCalendar document with VCALENDAR boundaries.
///
/// Returns the successfully imported events. Issues encountered while
/// importing individual events are available through [parseIcs] instead.
///
/// An optional [timezoneResolver] can resolve time zone IDs that are not
/// defined by an embedded VTIMEZONE component.
///
/// Throws [IcsParseException] if the document structure is malformed.
List<MarkdayEvent> parseIcsEvents(
  String source, {
  IcsTimezoneResolver? timezoneResolver,
}) {
  return parseIcs(source, timezoneResolver: timezoneResolver).events;
}

/// Parses an iCalendar document and returns its imported events and diagnostics.
///
/// [source] must contain an iCalendar document with VCALENDAR boundaries.
///
/// An optional [timezoneResolver] resolves time zone IDs that cannot be
/// resolved using embedded VTIMEZONE definitions.
///
/// Individual event parsing errors and unsupported features are reported
/// through [IcsParseResult.diagnostics]. Other valid events can still be
/// imported.
///
/// Throws [IcsParseException] if the document structure is malformed.
IcsParseResult parseIcs(
  String source, {
  IcsTimezoneResolver? timezoneResolver,
}) {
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
    return const IcsParseResult(
      [],
      [],
    );
  }

  final bases = <String, _IcsEvent>{};
  final exceptions = <String, List<_IcsEvent>>{};

  for (final raw in rawEvents) {
    final uid = raw.property('UID')?.value.trim();
    final recurrenceId = raw.property('RECURRENCE-ID');
    final status = raw.property('STATUS')?.value.toUpperCase();

    if (recurrenceId != null) {
      // Keep cancelled overrides so their dates can be added to skipDates.
      if (uid != null) {
        exceptions.putIfAbsent(uid, () => []).add(raw);
      }
      continue;
    }

    // Skip cancelled base events.
    if (status == 'CANCELLED') continue;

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
        timezoneResolver: timezoneResolver,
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

  return IcsParseResult(
      List.unmodifiable(events), List.unmodifiable(diagnostics));
}

MarkdayEvent? _parseBaseEvent(
  _IcsEvent raw, {
  required List<_IcsEvent>? exceptions,
  required Map<String, _IcsTimezone> declaredTimezones,
  required IcsTimezoneResolver? timezoneResolver,
  required List<IcsParseDiagnostic> diagnostics,
}) {
  final uid = raw.property('UID')?.value;
  final startProperty = raw.property('DTSTART');
  if (startProperty == null) {
    throw const IcsParseException(
      'VEVENT is missing DTSTART.',
    );
  }

  final start = _parseDate(
    startProperty,
    declaredTimezones,
    timezoneResolver,
  );
  final ruleProperty = raw.property('RRULE');
  MarkdayRecurrence? recurrence;

  if (ruleProperty != null) {
    try {
      recurrence = parseRRule(
        ruleProperty.value,
        start.calendarValue ?? start.value,
      ).copyWith(
        calendarStart: start.calendarValue ?? start.value,
        toLocalDateTime: start.toLocalDateTime,
      );
    } on UnsupportedError {
      final isYearly = RegExp(
        r'(?:^|;)FREQ=YEARLY(?:;|$)',
        caseSensitive: false,
      ).hasMatch(ruleProperty.value);

      if (isYearly) {
        diagnostics.add(IcsParseDiagnostic(
          'YEARLY recurrence is not supported; only the first occurrence was imported as a one-off event.',
          uid: uid,
        ));
      } else {
        throw UnsupportedError(
          'Unsupported RRULE "${ruleProperty.value}"; the base event was skipped.',
        );
      }
    } on FormatException catch (error) {
      throw IcsParseException('Invalid RRULE: ${error.message}');
    }
  }

  final end = _parseEnd(
    raw,
    start.value,
    declaredTimezones,
    timezoneResolver,
  );

  final skipDates = <DateTime>{};
  final rescheduled = <DateTime, DateTime>{};
  final additionalDates = <DateTime, DateTime>{};

  for (final rdate in raw.propertiesNamed('RDATE')) {
    for (final value in rdate.value.split(',')) {
      if (value.trim().isEmpty) continue;

      try {
        final additional = _parseDateValue(
          value.trim(),
          rdate.params,
          declaredTimezones,
          timezoneResolver,
        );

        final calendarDate = additional.calendarValue ?? additional.value;

        final localDate =
            additional.toLocalDateTime?.call(calendarDate) ?? additional.value;

        additionalDates[calendarDate] = localDate;
      } on IcsParseException {
        diagnostics.add(IcsParseDiagnostic(
          'Invalid RDATE value "$value" was ignored.',
          uid: uid,
        ));
      }
    }
  }

  for (final exdate in raw.propertiesNamed('EXDATE')) {
    for (final value in exdate.value.split(',')) {
      if (value.trim().isEmpty) continue;

      try {
        final excluded = _parseDateValue(
          value.trim(),
          exdate.params,
          declaredTimezones,
          timezoneResolver,
        );

        final calendarDate = excluded.calendarValue ?? excluded.value;

        skipDates.add(DateTime.utc(
          calendarDate.year,
          calendarDate.month,
          calendarDate.day,
        ));
      } on IcsParseException {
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
        final original = _parseDate(
          recurrenceId,
          declaredTimezones,
          timezoneResolver,
        );

        final originalCalendarDate = original.calendarValue ?? original.value;

        final status = exception.property('STATUS')?.value.toUpperCase();

        if (status == 'CANCELLED') {
          skipDates.add(DateTime.utc(
            originalCalendarDate.year,
            originalCalendarDate.month,
            originalCalendarDate.day,
          ));
          continue;
        }

        final movedProperty = exception.property('DTSTART');
        if (movedProperty == null) continue;

        final moved = _parseDate(
          movedProperty,
          declaredTimezones,
          timezoneResolver,
        );

        final originalLocal = original.toLocalDateTime?.call(
              originalCalendarDate,
            ) ??
            original.value;

        final movedLocal = moved.toLocalDateTime?.call(
              moved.calendarValue ?? moved.value,
            ) ??
            moved.value;

        rescheduled[originalLocal] = movedLocal;
      } on IcsParseException {
        diagnostics.add(IcsParseDiagnostic(
          'Invalid RECURRENCE-ID override was ignored.',
          uid: uid,
        ));
      }
    }
  }

  if (recurrence != null) {
    recurrence = recurrence.copyWith(
      skipDates: skipDates,
      rescheduled: rescheduled,
      additionalDates: additionalDates,
    );
  }

  final event = MarkdayEvent(
    title: raw.property('SUMMARY')?.text ?? 'Untitled event',
    date: start.value,
    end: end,
    description: raw.property('DESCRIPTION')?.text,
    url: Uri.tryParse(raw.property('URL')?.value.trim() ?? ''),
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

Map<String, _IcsTimezone> _declaredTimezones(List<String> lines) {
  final timezones = <String, _IcsTimezone>{};

  String? currentTimezone;
  _IcsTimezoneObservanceBuilder? currentObservance;
  final observances = <_IcsTimezoneObservance>[];

  for (final line in lines) {
    final structure = line.toUpperCase();

    if (structure == 'BEGIN:VTIMEZONE') {
      currentTimezone = null;
      observances.clear();
      currentObservance = null;
      continue;
    }

    if (structure == 'END:VTIMEZONE') {
      if (currentTimezone != null && observances.isNotEmpty) {
        timezones[currentTimezone] = _IcsTimezone(
          List.unmodifiable(observances),
        );
      }
      currentTimezone = null;
      currentObservance = null;
      continue;
    }

    if (structure == 'BEGIN:STANDARD' || structure == 'BEGIN:DAYLIGHT') {
      currentObservance = _IcsTimezoneObservanceBuilder();
      continue;
    }

    if (structure == 'END:STANDARD' || structure == 'END:DAYLIGHT') {
      final builder = currentObservance;
      if (builder != null) {
        final observance = builder.build();
        if (observance != null) observances.add(observance);
      }
      currentObservance = null;
      continue;
    }

    final property = _IcsProperty.parse(line);
    if (property == null) continue;

    if (currentObservance != null) {
      switch (property.name) {
        case 'DTSTART':
          currentObservance.start = _parseFloatingDateTime(property.value);
          break;
        case 'TZOFFSETFROM':
          currentObservance.offsetFrom = _parseUtcOffset(property.value);
          break;
        case 'TZOFFSETTO':
          currentObservance.offsetTo = _parseUtcOffset(property.value);
          break;
        case 'RRULE':
          currentObservance.rule = property.value;
          break;
        case 'RDATE':
          currentObservance.dates.addAll(
            property.value.split(',').map(_parseFloatingDateTime),
          );
          break;
      }
    } else if (property.name == 'TZID') {
      currentTimezone = property.value.trim();
    }
  }

  return timezones;
}

Duration? _parseUtcOffset(String value) {
  final match = RegExp(r'^([+-])(\d{2})(\d{2})(\d{2})?$').firstMatch(value);

  if (match == null) return null;

  final sign = match.group(1) == '-' ? -1 : 1;
  final hours = int.parse(match.group(2)!);
  final minutes = int.parse(match.group(3)!);
  final seconds = int.parse(match.group(4) ?? '0');

  if (hours > 23 || minutes > 59 || seconds > 59) return null;

  return Duration(
    seconds: sign * (hours * 3600 + minutes * 60 + seconds),
  );
}

DateTime _parseFloatingDateTime(String value) {
  final match = RegExp(
    r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})$',
  ).firstMatch(value);

  if (match == null) {
    throw FormatException('Invalid timezone transition date-time', value);
  }

  int field(int group) => int.parse(match[group]!);

  final date = DateTime(
    field(1),
    field(2),
    field(3),
    field(4),
    field(5),
    field(6),
  );

  if (date.year != field(1) ||
      date.month != field(2) ||
      date.day != field(3) ||
      date.hour != field(4) ||
      date.minute != field(5) ||
      date.second != field(6)) {
    throw FormatException('Invalid timezone transition date-time', value);
  }

  return date;
}

class _IcsTimezoneTransition {
  const _IcsTimezoneTransition(this.instant, this.offsetTo);

  final DateTime instant;
  final Duration offsetTo;
}

/// Returns null when the embedded timezone definition is incomplete
/// or contains a transition rule that we cannot safely interpret.
Duration? _offsetForEmbeddedTimezone(
  _IcsTimezone timezone,
  DateTime wallTime,
) {
  if (timezone.observances.isEmpty) return null;

  final transitions = <_IcsTimezoneTransition>[];

  for (final observance in timezone.observances) {
    // A fixed-offset timezone does not need recurring transitions.
    if (observance.offsetFrom == observance.offsetTo &&
        observance.rule == null &&
        observance.dates.isEmpty) {
      continue;
    }

    // A changing offset without a recurrence rule or explicit dates
    // is not enough to describe future daylight-saving transitions.
    if (observance.rule == null &&
        observance.offsetFrom != observance.offsetTo) {
      return null;
    }

    final dates = <DateTime>[
      observance.start,
      ...observance.dates,
    ];

    if (observance.rule != null) {
      final generated = _yearlyTransitionDates(
        observance.start,
        observance.rule!,
        wallTime.year,
      );
      if (generated == null) return null;
      dates.addAll(generated);
    }

    for (final date in dates) {
      final utc = DateTime.utc(
        date.year,
        date.month,
        date.day,
        date.hour,
        date.minute,
        date.second,
      ).subtract(observance.offsetFrom);

      transitions.add(
        _IcsTimezoneTransition(utc, observance.offsetTo),
      );
    }
  }

  if (transitions.isEmpty) {
    // All observances describe the same fixed offset.
    final offsets =
        timezone.observances.map((observance) => observance.offsetTo).toSet();

    return offsets.length == 1 ? offsets.first : null;
  }

  transitions.sort(
    (a, b) => a.instant.compareTo(b.instant),
  );

  final wallAsUtc = DateTime.utc(
    wallTime.year,
    wallTime.month,
    wallTime.day,
    wallTime.hour,
    wallTime.minute,
    wallTime.second,
  );

  _IcsTimezoneTransition? latest;

  for (final transition in transitions) {
    if (!transition.instant.isAfter(wallAsUtc)) {
      latest = transition;
    } else {
      break;
    }
  }

  if (latest != null) return latest.offsetTo;

  // Before the first known transition, use its starting offset.
  return timezone.observances
      .reduce((a, b) => a.start.isBefore(b.start) ? a : b)
      .offsetFrom;
}

/// Generates yearly transition dates for common VTIMEZONE RRULE patterns.
/// Returns null for unsupported or invalid rules.
List<DateTime>? _yearlyTransitionDates(
  DateTime start,
  String rule,
  int targetYear,
) {
  final parts = <String, String>{};

  for (final part in rule.toUpperCase().split(';')) {
    final pair = part.split('=');
    if (pair.length != 2 ||
        pair[0].isEmpty ||
        pair[1].isEmpty ||
        parts.containsKey(pair[0])) {
      return null;
    }
    parts[pair[0]] = pair[1];
  }

  if (parts['FREQ'] != 'YEARLY') return null;

  const allowed = {
    'FREQ',
    'INTERVAL',
    'BYMONTH',
    'BYDAY',
    'BYMONTHDAY',
    'UNTIL',
  };

  if (parts.keys.any((key) => !allowed.contains(key))) return null;

  final interval = int.tryParse(parts['INTERVAL'] ?? '1');
  if (interval == null || interval < 1) return null;

  final month = int.tryParse(parts['BYMONTH'] ?? '${start.month}');
  if (month == null || month < 1 || month > 12) return null;

  final monthDayValue = parts['BYMONTHDAY'];
  final byDayValue = parts['BYDAY'];

  if (monthDayValue != null && byDayValue != null) return null;

  final until = parts['UNTIL'];
  if (until != null && !RegExp(r'^\d{8}(?:T\d{6}Z?)?$').hasMatch(until)) {
    return null;
  }

  final results = <DateTime>[];

  for (var year = start.year; year <= targetYear + 1; year++) {
    if ((year - start.year) % interval != 0) continue;

    var date = DateTime(year, month, start.day);

    if (monthDayValue != null) {
      final day = int.tryParse(monthDayValue);
      if (day == null || day < 1 || day > 31) return null;
      date = DateTime(year, month, day);
      if (date.month != month) return null;
    } else if (byDayValue != null) {
      final match = RegExp(
        r'^([+-]?[1-5])?(MO|TU|WE|TH|FR|SA|SU)$',
      ).firstMatch(byDayValue);

      if (match == null) return null;

      const weekdays = {
        'MO': DateTime.monday,
        'TU': DateTime.tuesday,
        'WE': DateTime.wednesday,
        'TH': DateTime.thursday,
        'FR': DateTime.friday,
        'SA': DateTime.saturday,
        'SU': DateTime.sunday,
      };

      final weekday = weekdays[match.group(2)]!;
      final ordinal = int.tryParse(match.group(1) ?? '1')!;

      if (ordinal > 0) {
        final first = DateTime(year, month, 1);
        final difference = (weekday - first.weekday + 7) % 7;
        date = DateTime(year, month, 1 + difference + (ordinal - 1) * 7);
      } else {
        final lastDay = DateTime(year, month + 1, 0);
        final difference = (lastDay.weekday - weekday + 7) % 7;
        date = DateTime(year, month, lastDay.day - difference);
        if (ordinal < -1) {
          date = DateTime(year, month, date.day + (ordinal + 1) * 7);
        }
      }

      if (date.month != month) continue;
    }

    final transition = DateTime(
      year,
      month,
      date.day,
      start.hour,
      start.minute,
      start.second,
    );

    if (transition.isBefore(start)) continue;

    if (until != null) {
      final untilDate = _parseFloatingDateTime(
        until.length == 8 ? '${until}T000000' : until.replaceAll('Z', ''),
      );
      if (transition.isAfter(untilDate)) continue;
    }

    results.add(transition);
  }

  return results;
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
  const _IcsDate(
    this.value,
    this.isDate, {
    this.calendarValue,
    this.toLocalDateTime,
  });

  final DateTime value;
  final bool isDate;

  /// Original date and time before conversion to device-local time.
  final DateTime? calendarValue;

  /// Converts a date and time in the original calendar context to local time.
  final DateTime Function(DateTime)? toLocalDateTime;
}

class _IcsTimezone {
  const _IcsTimezone(this.observances);

  final List<_IcsTimezoneObservance> observances;
}

class _IcsTimezoneObservanceBuilder {
  DateTime? start;
  Duration? offsetFrom;
  Duration? offsetTo;
  String? rule;
  final dates = <DateTime>[];

  _IcsTimezoneObservance? build() {
    final startValue = start;
    final fromValue = offsetFrom;
    final toValue = offsetTo;

    if (startValue == null || fromValue == null || toValue == null) {
      return null;
    }

    return _IcsTimezoneObservance(
      start: startValue,
      offsetFrom: fromValue,
      offsetTo: toValue,
      rule: rule,
      dates: List.unmodifiable(dates),
    );
  }
}

class _IcsTimezoneObservance {
  const _IcsTimezoneObservance({
    required this.start,
    required this.offsetFrom,
    required this.offsetTo,
    this.rule,
    this.dates = const [],
  });

  final DateTime start;
  final Duration offsetFrom;
  final Duration offsetTo;
  final String? rule;
  final List<DateTime> dates;
}

_IcsDate _parseDate(
  _IcsProperty property,
  Map<String, _IcsTimezone> declaredTimezones,
  IcsTimezoneResolver? timezoneResolver,
) {
  return _parseDateValue(
    property.value,
    property.params,
    declaredTimezones,
    timezoneResolver,
  );
}

_IcsDate _parseDateValue(
  String value,
  Map<String, String> params,
  Map<String, _IcsTimezone> declaredTimezones,
  IcsTimezoneResolver? timezoneResolver,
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

    return _IcsDate(date, true, calendarValue: date);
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

  final wallTime = DateTime(year, month, day, hour, minute, second);

  if (match.group(7) == 'Z') {
    final utc = DateTime.utc(year, month, day, hour, minute, second);

    return _IcsDate(
      utc.toLocal(),
      false,
      calendarValue: utc,
      toLocalDateTime: (date) => DateTime.utc(
        date.year,
        date.month,
        date.day,
        date.hour,
        date.minute,
        date.second,
      ).toLocal(),
    );
  }

  final tzid = params['TZID'];

  if (tzid != null) {
    final normalized = tzid.trim();
    final embeddedTimezone = declaredTimezones[normalized];

    if (embeddedTimezone != null) {
      DateTime? resolveEmbedded(DateTime date) {
        final offset = _offsetForEmbeddedTimezone(embeddedTimezone, date);
        if (offset == null) return null;

        return DateTime.utc(
          date.year,
          date.month,
          date.day,
          date.hour,
          date.minute,
          date.second,
        ).subtract(offset);
      }

      final utc = resolveEmbedded(wallTime);

      if (utc != null) {
        return _IcsDate(
          utc.toLocal(),
          false,
          calendarValue: wallTime,
          toLocalDateTime: (date) {
            final resolved = resolveEmbedded(date);
            if (resolved == null) {
              throw IcsParseException(
                'Unable to resolve time zone "$normalized" for "$date".',
              );
            }
            return resolved.toLocal();
          },
        );
      }
    }

    if (timezoneResolver != null) {
      DateTime? resolveWithApplication(DateTime date) {
        try {
          return timezoneResolver(normalized, date)?.toUtc();
        } catch (_) {
          return null;
        }
      }

      final utc = resolveWithApplication(wallTime);

      if (utc != null) {
        return _IcsDate(
          utc.toLocal(),
          false,
          calendarValue: wallTime,
          toLocalDateTime: (date) {
            final resolved = resolveWithApplication(date);
            if (resolved == null) {
              throw IcsParseException(
                'Unable to resolve time zone "$normalized" for "$date".',
              );
            }
            return resolved.toLocal();
          },
        );
      }
    }

    throw IcsParseException(
      'Unknown time zone "$normalized" for "$value".',
    );
  }

  // Floating date-times have no timezone information.
  // Preserve their original wall-clock time.
  return _IcsDate(
    wallTime,
    false,
    calendarValue: wallTime,
    toLocalDateTime: (date) => date,
  );
}

DateTime? _parseEnd(
  _IcsEvent raw,
  DateTime start,
  Map<String, _IcsTimezone> declaredTimezones,
  IcsTimezoneResolver? timezoneResolver,
) {
  final dtEnd = raw.property('DTEND');
  if (dtEnd != null) {
    return _parseDate(
      dtEnd,
      declaredTimezones,
      timezoneResolver,
    ).value;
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
