import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

void main() {
  group('describeRecurrence', () {
    final start = DateTime(2026, 12, 21); // Monday

    test('describes daily recurrence', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
      );

      expect(describeRecurrence(recurrence, start: start), 'Every day');
    });

    test('describes daily recurrence with interval', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        interval: 2,
      );

      expect(describeRecurrence(recurrence, start: start), 'Every 2 days');
    });

    test('uses the event weekday in the default weekly recurrence', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
      );

      expect(describeRecurrence(recurrence, start: start), 'Every Monday');
    });

    test('describes multiple weekdays in sorted natural language', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        interval: 2,
        weekdays: {4, 2},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every 2 weeks on Tuesday and Thursday',
      );
    });

    test('describes a weekly list without repeating "and"', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {1, 2, 3, 4, 5},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every Monday, Tuesday, Wednesday, Thursday and Friday',
      );
    });

    test('uses the event day when monthly monthDays are empty', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every month on the 21st',
      );
    });

    test('describes positive monthly days', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        monthDays: {1, 15},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every month on the 1st and 15th',
      );
    });

    test('orders positive days before days counted from month end', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        monthDays: {-1, 15, 1},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every month on the 1st, the 15th and the last day',
      );
    });

    test('describes the last day of the month', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        monthDays: {-1},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every month on the last day',
      );
    });

    test('describes days before the end of the month', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        monthDays: {-2},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every month on the second-to-last day',
      );
    });

    test('describes monthly interval', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.monthly,
        interval: 3,
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every 3 months on the 21st',
      );
    });

    test('describes until date', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        until: DateTime(2027, 1, 4),
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every day, until 4 Jan',
      );
    });

    test('never displays "1 time"', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 1,
      );

      expect(describeRecurrence(recurrence, start: start), 'Every Monday');
    });

    test('describes plural count correctly', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 10,
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every Monday, 10 times',
      );
    });

    test('subtracts skipped scheduled dates from the displayed count', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        count: 11,
        skipDates: {DateTime(2027, 1, 1)},
      );

      expect(
        describeRecurrence(recurrence, start: DateTime(2026, 12, 22)),
        'Every day, 10 times, except 1 Jan',
      );
    });

    test('does not subtract a skipped date outside the counted series', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        count: 3,
        skipDates: {DateTime(2027, 1, 1)},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every day, 3 times, except 1 Jan',
      );
    });

    test('describes one skipped date', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        skipDates: {DateTime(2026, 12, 25)},
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every day, except 25 Dec',
      );
    });

    test('describes two skipped dates', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        skipDates: {
          DateTime(2026, 12, 25),
          DateTime(2026, 12, 26),
        },
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every day, except 25 Dec and 26 Dec',
      );
    });

    test('summarizes more than two skipped dates', () {
      final recurrence = MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        skipDates: {
          DateTime(2026, 12, 25),
          DateTime(2026, 12, 26),
          DateTime(2026, 12, 27),
        },
      );

      expect(
        describeRecurrence(recurrence, start: start),
        'Every day, except 3 days',
      );
    });
  });
}
