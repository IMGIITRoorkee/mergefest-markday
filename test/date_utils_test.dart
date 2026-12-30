import 'package:flutter_test/flutter_test.dart';
import 'package:markday/src/date_utils.dart';

void main() {
  group('monthGridDays', () {
    test('starts on the Monday before the 1st and ends on a Sunday', () {
      // 1 December 2026 is a Tuesday.
      final days = monthGridDays(DateTime(2026, 12, 15));

      expect(days.first, DateTime(2026, 11, 30));
      expect(days.last, DateTime(2027, 1, 3));
      expect(days.length, 35);
    });

    test('fits a month that starts on Monday into four weeks', () {
      // February 2027 starts on a Monday and has 28 days.
      final days = monthGridDays(DateTime(2027, 2));

      expect(days.first, DateTime(2027, 2, 1));
      expect(days.last, DateTime(2027, 2, 28));
      expect(days.length, 28);
    });

    test('never repeats or skips a day', () {
      final days = monthGridDays(DateTime(2026, 3));

      for (var i = 1; i < days.length; i++) {
        expect(days[i].difference(days[i - 1]).inHours, closeTo(24, 1));
        expect(isSameDay(days[i], days[i - 1]), isFalse);
      }
    });
  });

  test('starts weeks on the chosen day', () {
    // 1 December 2026 is a Tuesday.
    final sunday = monthGridDays(
      DateTime(2026, 12),
      firstDayOfWeek: DateTime.sunday,
    );
    expect(sunday.first, DateTime(2026, 11, 29));
    expect(sunday.last, DateTime(2027, 1, 2));
    expect(sunday.length, 35);

    final saturday = monthGridDays(
      DateTime(2026, 12),
      firstDayOfWeek: DateTime.saturday,
    );
    expect(saturday.first, DateTime(2026, 11, 28));
    expect(saturday.last, DateTime(2027, 1, 1));
    expect(saturday.length, 35);
  });

  test('fits a month that starts on the chosen day into whole weeks', () {
    // February 2026 starts on a Sunday and has 28 days.
    final days = monthGridDays(
      DateTime(2026, 2),
      firstDayOfWeek: DateTime.sunday,
    );

    expect(days.first, DateTime(2026, 2, 1));
    expect(days.last, DateTime(2026, 2, 28));
    expect(days.length, 28);
  });

  test('always makes whole weeks that cover the month', () {
    for (var start = DateTime.monday; start <= DateTime.sunday; start++) {
      for (final month in [
        DateTime(2026, 2),
        DateTime(2026, 12),
        DateTime(2027, 2),
      ]) {
        final days = monthGridDays(month, firstDayOfWeek: start);
        final first = DateTime(month.year, month.month);
        final last = DateTime(month.year, month.month + 1, 0);

        expect(days.length % 7, 0);
        expect(days.first.weekday, start);
        expect(days.first.isAfter(first), isFalse);
        expect(first.difference(days.first).inDays, lessThan(7));
        expect(days.last.isBefore(last), isFalse);
        expect(days.last.difference(last).inDays, lessThan(7));
      }
    }
  });

  test('addMonths crosses year boundaries', () {
    expect(addMonths(DateTime(2026, 12), 1), DateTime(2027, 1));
    expect(addMonths(DateTime(2027, 1), -1), DateTime(2026, 12));
  });

  test('isSameDay ignores the time of day', () {
    expect(
        isSameDay(DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 23)), isTrue);
    expect(isSameDay(DateTime(2026, 12, 7), DateTime(2026, 12, 8)), isFalse);
    expect(isSameDay(null, DateTime(2026, 12, 7)), isFalse);
  });

  test('viewerTime converts a time in UTC and leaves a local time alone', () {
    final utc = DateTime.utc(2026, 12, 15, 20);
    final local = DateTime(2026, 12, 15, 20);

    expect(viewerTime(utc), utc.toLocal());
    expect(viewerTime(utc).isUtc, isFalse);
    expect(viewerTime(local), same(local));
  });
}
