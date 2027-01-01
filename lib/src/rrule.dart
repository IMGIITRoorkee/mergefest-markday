import 'date_utils.dart';
import 'markday_recurrence.dart';

const _weekdays = {
  'MO': DateTime.monday,
  'TU': DateTime.tuesday,
  'WE': DateTime.wednesday,
  'TH': DateTime.thursday,
  'FR': DateTime.friday,
  'SA': DateTime.saturday,
  'SU': DateTime.sunday,
};

const _supportedParts = {
  'FREQ',
  'INTERVAL',
  'BYDAY',
  'BYMONTHDAY',
  'UNTIL',
  'COUNT',
  'WKST',
};

const _unsupportedParts = {
  'BYSECOND',
  'BYMINUTE',
  'BYHOUR',
  'BYYEARDAY',
  'BYWEEKNO',
  'BYMONTH',
  'BYSETPOS',
};

/// See [MarkdayRecurrence.fromRRule].
MarkdayRecurrence parseRRule(String rule, DateTime start) {
  final parts = _splitParts(rule);

  final frequency = switch (parts['FREQ']) {
    'DAILY' => MarkdayFrequency.daily,
    'WEEKLY' => MarkdayFrequency.weekly,
    'MONTHLY' => MarkdayFrequency.monthly,
    'YEARLY' ||
    'HOURLY' ||
    'MINUTELY' ||
    'SECONDLY' =>
      throw UnsupportedError('FREQ=${parts['FREQ']} is not supported'),
    _ => throw FormatException('Missing or invalid FREQ', rule),
  };
  final interval = _positiveInt(parts, 'INTERVAL') ?? 1;
  final count = _positiveInt(parts, 'COUNT');

  final byDay = parts['BYDAY'];
  if (byDay != null && frequency != MarkdayFrequency.weekly) {
    throw UnsupportedError('BYDAY is only supported with FREQ=WEEKLY');
  }
  final weekdays = {
    if (byDay != null)
      for (final day in byDay.split(',')) _parseWeekday(day),
  };

  final byMonthDay = parts['BYMONTHDAY'];
  if (byMonthDay != null && frequency != MarkdayFrequency.monthly) {
    throw UnsupportedError('BYMONTHDAY is only supported with FREQ=MONTHLY');
  }
  final monthDays = {
    if (byMonthDay != null)
      for (final day in byMonthDay.split(',')) _parseMonthDay(day),
  };

  final weekStart = parts['WKST'];
  if (weekStart != null) {
    final first = _parseWeekday(weekStart);
    final days = {
      start.weekday,
      ...weekdays,
    };
    // markday's weeks start on Monday. Another week start only changes the
    // result if it splits the series' days into different weeks.
    final sameWeeks =
        days.every((day) => day < first) || days.every((day) => day >= first);
    if (frequency == MarkdayFrequency.weekly && interval > 1 && !sameWeeks) {
      throw UnsupportedError('WKST=$weekStart is not supported for this rule');
    }
  }

  final untilValue = parts['UNTIL'];
  if (untilValue != null && count != null) {
    throw FormatException('UNTIL and COUNT can\'t be used together', rule);
  }
  final until = untilValue == null ? null : _parseUntil(untilValue, start);
  if (until != null && until.isBefore(dateOnly(start))) {
    throw FormatException('UNTIL is before the start of the series', rule);
  }

  return MarkdayRecurrence(
    frequency: frequency,
    interval: interval,
    weekdays: weekdays,
    monthDays: monthDays,
    until: until,
    count: count,
  );
}

Map<String, String> _splitParts(String rule) {
  final parts = <String, String>{};
  for (final raw in rule.toUpperCase().split(';')) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final pair = part.split('=');
    if (pair.length != 2 || pair[0].isEmpty || pair[1].isEmpty) {
      throw FormatException('Expected NAME=VALUE, got "$part"', rule);
    }
    final [name, value] = pair;
    if (_unsupportedParts.contains(name)) {
      throw UnsupportedError('$name is not supported');
    }
    if (!_supportedParts.contains(name)) {
      throw FormatException('Unknown rule part "$name"', rule);
    }
    if (parts.containsKey(name)) {
      throw FormatException('$name is given twice', rule);
    }
    parts[name] = value;
  }
  return parts;
}

int? _positiveInt(Map<String, String> parts, String name) {
  final value = parts[name];
  if (value == null) return null;
  final number = RegExp(r'^\d+$').hasMatch(value) ? int.parse(value) : 0;
  if (number < 1) {
    throw FormatException('$name must be a positive number', value);
  }
  return number;
}

int _parseWeekday(String value) {
  final weekday = _weekdays[value];
  if (weekday != null) return weekday;
  if (RegExp(r'^[+-]?\d+(MO|TU|WE|TH|FR|SA|SU)$').hasMatch(value)) {
    throw UnsupportedError('BYDAY=$value is not supported');
  }
  throw FormatException('Invalid weekday', value);
}

int _parseMonthDay(String value) {
  final day = RegExp(r'^[+-]?\d{1,2}$').hasMatch(value) ? int.parse(value) : 0;
  if (day == 0 || day.abs() > 31) {
    throw FormatException('Invalid BYMONTHDAY', value);
  }
  return day;
}

/// The last day with an occurrence that `UNTIL` allows.
DateTime _parseUntil(String value, DateTime start) {
  final match =
      RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$')
          .firstMatch(value);
  if (match == null) throw FormatException('Invalid UNTIL', value);
  int field(int group) => int.parse(match[group] ?? '0');

  final day = DateTime(field(1), field(2), field(3));
  // DateTime rolls 30 February over to March instead of rejecting it.
  if (day.month != field(2) ||
      day.day != field(3) ||
      field(4) > 23 ||
      field(5) > 59 ||
      field(6) > 59) {
    throw FormatException('Invalid UNTIL', value);
  }
  if (match[4] == null) return day;

  // Without a Z the time is in the same zone as the start.
  final isUtc = match[7] != null || start.isUtc;
  final written = (isUtc ? DateTime.utc : DateTime.new)(
      field(1), field(2), field(3), field(4), field(5), field(6));
  final moment = start.isUtc ? written : written.toLocal();

  final isTooLate = atTimeOf(start, moment).isAfter(moment);
  return DateTime(moment.year, moment.month, moment.day - (isTooLate ? 1 : 0));
}
