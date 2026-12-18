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
}
