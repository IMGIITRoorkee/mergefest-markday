import 'markday_recurrence.dart';

/// Describes when an event repeats in a short sentence.
///
/// The returned text is English. Apps that need different wording or another
/// language can use [recurrence.frequency] and its other fields to build their
/// own description instead of displaying this string.
String describeRecurrence(
  MarkdayRecurrence recurrence, {
  required DateTime start,
}) {
  final interval = recurrence.interval;
  late String description;

  switch (recurrence.frequency) {
    case MarkdayFrequency.daily:
      description = interval == 1 ? 'Every day' : 'Every $interval days';
      break;

    case MarkdayFrequency.weekly:
      final weekdays = (recurrence.weekdays.isEmpty
          ? [start.weekday]
          : recurrence.weekdays.toList())
        ..sort();

      const names = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      final days = _joinList(weekdays.map((day) => names[day - 1]).toList());

      if (interval == 1 && weekdays.length == 1) {
        description = 'Every $days';
      } else if (interval == 1) {
        description = 'Every $days';
      } else {
        description = 'Every $interval weeks on $days';
      }
      break;

    case MarkdayFrequency.monthly:
      final monthDays = (recurrence.monthDays.isEmpty
          ? [start.day]
          : recurrence.monthDays.toList())
        ..sort((a, b) {
          // Positive dates occur before dates counted back from month end.
          if (a.isNegative != b.isNegative) return a.isNegative ? 1 : -1;
          return a.abs().compareTo(b.abs());
        });

      final hasNegativeDays = monthDays.any((day) => day < 0);

      final days = _joinList(monthDays.map((day) {
        if (day < 0) {
          final distance = day.abs();
          if (distance == 1) return 'the last day';
          return 'the ${_ordinalWord(distance)}-to-last day';
        }

        final ordinal = _ordinal(day);
        if (hasNegativeDays || day == monthDays.first) {
          return 'the $ordinal';
        }
        return ordinal;
      }).toList());

      final intervalText =
          interval == 1 ? 'Every month' : 'Every $interval months';
      description = '$intervalText on $days';
      break;
  }

  if (recurrence.until != null) {
    description += ', until ${_formatShortDate(recurrence.until!)}';
  }

  if (recurrence.count != null) {
    final count = _countAfterSkippedDates(recurrence, start);
    if (count > 1) description += ', $count times';
  }

  final skippedDates = recurrence.skipDates.map(_dateOnly).toSet().toList()
    ..sort();

  if (skippedDates.length == 1) {
    description += ', except ${_formatShortDate(skippedDates.first)}';
  } else if (skippedDates.length == 2) {
    description += ', except ${_formatShortDate(skippedDates[0])}'
        ' and ${_formatShortDate(skippedDates[1])}';
  } else if (skippedDates.length > 2) {
    description += ', except ${skippedDates.length} days';
  }

  return description;
}

int _countAfterSkippedDates(MarkdayRecurrence recurrence, DateTime start) {
  final count = recurrence.count!;
  final skipped = recurrence.skipDates.map(_dateOnly).toSet();
  var actualCount = 0;
  var scheduledCount = 0;

  for (final date in _scheduledDates(recurrence, start)) {
    if (scheduledCount == count) break;
    scheduledCount++;
    if (!skipped.contains(date)) actualCount++;
  }

  return actualCount;
}

Iterable<DateTime> _scheduledDates(
  MarkdayRecurrence recurrence,
  DateTime start,
) sync* {
  final first = _dateOnly(start);
  yield first;

  switch (recurrence.frequency) {
    case MarkdayFrequency.daily:
      for (var period = 1;; period++) {
        yield first.add(Duration(days: period * recurrence.interval));
      }

    case MarkdayFrequency.weekly:
      final weekdays = recurrence.weekdays.isEmpty
          ? [start.weekday]
          : recurrence.weekdays.toList()
        ..sort();
      final monday = first.subtract(Duration(days: first.weekday - 1));
      for (var period = 0;; period++) {
        for (final weekday in weekdays) {
          final date = monday.add(Duration(
            days: period * 7 * recurrence.interval + weekday - 1,
          ));
          if (date.isAfter(first)) yield date;
        }
      }

    case MarkdayFrequency.monthly:
      final monthDays =
          recurrence.monthDays.isEmpty ? [start.day] : recurrence.monthDays;
      for (var period = 0;; period++) {
        final month = DateTime(
          first.year,
          first.month + period * recurrence.interval,
        );
        final lastDay = DateTime(month.year, month.month + 1, 0).day;
        final dates = {
          for (final day in monthDays) day > 0 ? day : lastDay + 1 + day,
        }.where((day) => day >= 1 && day <= lastDay).toList()
          ..sort();
        for (final day in dates) {
          final date = DateTime(month.year, month.month, day);
          if (date.isAfter(first)) yield date;
        }
      }
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _joinList(List<String> items) {
  if (items.length < 2) return items.single;
  if (items.length == 2) return '${items[0]} and ${items[1]}';
  return '${items.sublist(0, items.length - 1).join(', ')}'
      ' and ${items.last}';
}

/// Returns an ordinal number, such as 1st, 2nd or 3rd.
String _ordinal(int number) => '$number${_ordinalSuffix(number)}';

String _ordinalSuffix(int number) {
  if (number % 100 >= 11 && number % 100 <= 13) return 'th';

  switch (number % 10) {
    case 1:
      return 'st';
    case 2:
      return 'nd';
    case 3:
      return 'rd';
    default:
      return 'th';
  }
}

String _ordinalWord(int number) {
  const words = {
    2: 'second',
    3: 'third',
    4: 'fourth',
    5: 'fifth',
    6: 'sixth',
    7: 'seventh',
    8: 'eighth',
    9: 'ninth',
    10: 'tenth',
  };
  return words[number] ?? _ordinal(number);
}

/// Formats a date as day and abbreviated month.
String _formatShortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return '${date.day} ${months[date.month - 1]}';
}
