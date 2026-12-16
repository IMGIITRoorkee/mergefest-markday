import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/recurrence.dart';

List<DateTime> occurrences(
  DateTime start,
  MarkdayRecurrence? recurrence, {
  DateTime? from,
  required DateTime to,
}) =>
    occurrencesBetween(
      MarkdayEvent(title: 'Test', date: start, recurrence: recurrence),
      from ?? start,
      to,
    ).toList();

void main() {
  test('a one-off event happens once, on any day of the range', () {
    final date = DateTime(2027, 1, 3, 9);

    expect(occurrences(date, null, to: DateTime(2027, 1, 3)), [date]);
    expect(
      occurrences(date, null,
          from: DateTime(2027, 1, 3, 23), to: DateTime(2027, 1, 9)),
      [date],
    );
    expect(
      occurrences(date, null,
          from: DateTime(2026, 11, 30), to: DateTime(2027, 1, 2)),
      isEmpty,
    );
  });

  test('includes a recurring event later on the last day', () {
    expect(
      occurrences(
        DateTime(2027, 1, 1, 9),
        MarkdayRecurrence(frequency: MarkdayFrequency.daily),
        from: DateTime(2027, 1, 2),
        to: DateTime(2027, 1, 3),
      ),
      [DateTime(2027, 1, 2, 9), DateTime(2027, 1, 3, 9)],
    );
  });

  test('includes an evening event on the until day', () {
    expect(
      occurrences(
        DateTime(2027, 4, 28, 18),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          until: DateTime(2027, 4, 30),
        ),
        to: DateTime(2027, 5, 31),
      ),
      [
        DateTime(2027, 4, 28, 18),
        DateTime(2027, 4, 29, 18),
        DateTime(2027, 4, 30, 18),
      ],
    );
  });

  test('monthly on the 31st skips shorter months', () {
    expect(
      occurrences(
        DateTime(2027, 1, 31, 9),
        MarkdayRecurrence(frequency: MarkdayFrequency.monthly),
        to: DateTime(2027, 7, 31),
      ),
      [
        for (final month in [1, 3, 5, 7]) DateTime(2027, month, 31, 9),
      ],
    );
  });

  test('a month day given from both ends happens once', () {
    expect(
      occurrences(
        DateTime(2027, 1, 31, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly,
          monthDays: {31, -1},
        ),
        to: DateTime(2027, 2, 28),
      ),
      [DateTime(2027, 1, 31, 9), DateTime(2027, 2, 28, 9)],
    );
  });

  test('a rule that never matches again still ends', () {
    expect(
      occurrences(
        DateTime(2027, 2, 10, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.monthly,
          interval: 12,
          monthDays: {30},
          count: 5,
        ),
        to: DateTime(2040),
      ),
      [DateTime(2027, 2, 10, 9)],
    );
  });

  // These only meet a clock change when run in a zone that has one, such as
  // TZ=America/New_York.
  test('keeps the time of day across daylight saving changes', () {
    for (final start in [DateTime(2027, 3, 12, 9), DateTime(2027, 11, 5, 9)]) {
      expect(
        occurrences(
          start,
          MarkdayRecurrence(frequency: MarkdayFrequency.daily, count: 5),
          to: DateTime(2027, 12, 31),
        ),
        [
          for (var i = 0; i < 5; i++)
            DateTime(start.year, start.month, start.day + i, 9),
        ],
      );
    }
  });

  test('gives the same days whether or not it starts from the beginning', () {
    final start = DateTime(2026, 1, 14, 9);
    final rules = [
      MarkdayRecurrence(frequency: MarkdayFrequency.daily, interval: 3),
      MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        interval: 2,
        weekdays: {DateTime.monday, DateTime.sunday},
      ),
      MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        interval: 2,
        monthDays: {1, 30, -1},
      ),
    ];

    for (final rule in rules) {
      final all = occurrences(start, rule, to: DateTime(2027, 12, 31));
      for (var i = 0; i < 600; i += 7) {
        final from = DateTime(2026, 1, 1 + i);
        final to = DateTime(2026, 1, 1 + i + 34);
        final expected = all.where((date) =>
            !date.isBefore(from) &&
            date.isBefore(DateTime(to.year, to.month, to.day + 1)));

        expect(occurrences(start, rule, from: from, to: to), expected);
        // A count steps from the start instead of jumping ahead.
        expect(
          occurrences(start, rule.copyWith(count: 10000), from: from, to: to),
          expected,
        );
      }
    }
  });

  test('a series starting mid-week has nothing before its start', () {
    expect(
      occurrences(
        DateTime(2027, 1, 14, 9), // a Thursday
        MarkdayRecurrence(
          frequency: MarkdayFrequency.weekly,
          weekdays: {DateTime.friday, DateTime.monday},
          count: 4,
        ),
        from: DateTime(2027, 1, 1),
        to: DateTime(2027, 2, 28),
      ),
      [
        // The start counts even though it isn't a Monday or Friday.
        DateTime(2027, 1, 14, 9),
        DateTime(2027, 1, 15, 9),
        DateTime(2027, 1, 18, 9),
        DateTime(2027, 1, 22, 9),
      ],
    );
  });

  test('skipped dates match by day and still use up the count', () {
    expect(
      occurrences(
        DateTime(2027, 1, 1, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          count: 4,
          skipDates: {DateTime(2027, 1, 2), DateTime(2027, 1, 3, 17)},
        ),
        to: DateTime(2027, 1, 31),
      ),
      [DateTime(2027, 1, 1, 9), DateTime(2027, 1, 4, 9)],
    );
  });

  test('rejects an until before the start', () {
    expect(
      () => occurrences(
        DateTime(2027, 1, 2, 9),
        MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          until: DateTime(2027, 1, 1),
        ),
        to: DateTime(2027, 1, 31),
      ),
      throwsAssertionError,
    );
  });

  test('MarkdayRecurrence rejects invalid values', () {
    const daily = MarkdayFrequency.daily;
    const weekly = MarkdayFrequency.weekly;
    const monthly = MarkdayFrequency.monthly;

    for (final create in [
      () => MarkdayRecurrence(frequency: daily, interval: 0),
      () => MarkdayRecurrence(frequency: daily, count: 0),
      () =>
          MarkdayRecurrence(frequency: daily, count: 1, until: DateTime(2027)),
      () => MarkdayRecurrence(frequency: weekly, weekdays: {8}),
      () => MarkdayRecurrence(frequency: monthly, monthDays: {0}),
      () => MarkdayRecurrence(frequency: monthly, monthDays: {32}),
      () => MarkdayRecurrence(frequency: daily, weekdays: {1}),
      () => MarkdayRecurrence(frequency: weekly, monthDays: {1}),
    ]) {
      expect(create, throwsArgumentError);
    }
  });

  test('copyWith keeps the rest and swaps until and count', () {
    final original = MarkdayRecurrence(
      frequency: MarkdayFrequency.weekly,
      interval: 2,
      weekdays: {DateTime.tuesday},
      until: DateTime(2027, 4, 30),
    );

    final skipping = original.copyWith(skipDates: {DateTime(2027, 3, 4)});
    expect(skipping.interval, 2);
    expect(skipping.weekdays, {DateTime.tuesday});
    expect(skipping.until, DateTime(2027, 4, 30));
    expect(skipping.skipDates, {DateTime(2027, 3, 4)});

    final counted = original.copyWith(count: 3);
    expect(counted.until, isNull);
    expect(counted.copyWith(until: DateTime(2027, 5)).count, isNull);
  });
}
