import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

/// The days of [rule] from [start] to [to], after checking each occurrence
/// keeps the start's time of day.
List<DateTime> days(String rule, DateTime start, {DateTime? to}) {
  final event = MarkdayEvent(
    title: 'Test',
    date: start,
    recurrence: MarkdayRecurrence.fromRRule(rule, start: start),
  );
  return [
    for (final date in occurrencesBetween(event, start, to ?? DateTime(2010)))
      () {
        expect((date.hour, date.minute), (start.hour, start.minute));
        return DateTime(date.year, date.month, date.day);
      }(),
  ];
}

List<DateTime> inMonth(int year, int month, List<int> days) =>
    [for (final day in days) DateTime(year, month, day)];

List<DateTime> every(int step, DateTime first, DateTime last) => [
      for (var day = first;
          !day.isAfter(last);
          day = DateTime(day.year, day.month, day.day + step))
        day,
    ];

void main() {
  group('RFC 5545 section 3.8.5.3:', () {
    final start = DateTime(1997, 9, 2, 9);
    // The same moment as 9 AM in New York. UNTIL is a UTC time in the RFC, and
    // Dart has no New York time, so these examples run in UTC.
    final utcStart = DateTime.utc(1997, 9, 2, 13);

    test('daily for 10 occurrences', () {
      expect(
        days('FREQ=DAILY;COUNT=10', start),
        every(1, DateTime(1997, 9, 2), DateTime(1997, 9, 11)),
      );
    });

    test('daily until December 24, 1997', () {
      expect(
        days('FREQ=DAILY;UNTIL=19971224T000000Z', utcStart),
        every(1, DateTime(1997, 9, 2), DateTime(1997, 12, 23)),
      );
    });

    test('every other day, forever', () {
      expect(
        days('FREQ=DAILY;INTERVAL=2', start, to: DateTime(1997, 12, 3)),
        every(2, DateTime(1997, 9, 2), DateTime(1997, 12, 3)),
      );
    });

    test('every 10 days, 5 occurrences', () {
      expect(days('FREQ=DAILY;INTERVAL=10;COUNT=5', start), [
        ...inMonth(1997, 9, [2, 12, 22]),
        ...inMonth(1997, 10, [2, 12]),
      ]);
    });

    test('weekly for 10 occurrences', () {
      expect(
        days('FREQ=WEEKLY;COUNT=10', start),
        every(7, DateTime(1997, 9, 2), DateTime(1997, 11, 4)),
      );
    });

    test('weekly until December 24, 1997', () {
      expect(
        days('FREQ=WEEKLY;UNTIL=19971224T000000Z', utcStart),
        every(7, DateTime(1997, 9, 2), DateTime(1997, 12, 23)),
      );
    });

    test('every other week, forever', () {
      expect(
        days('FREQ=WEEKLY;INTERVAL=2;WKST=SU', start,
            to: DateTime(1998, 2, 17)),
        every(14, DateTime(1997, 9, 2), DateTime(1998, 2, 17)),
      );
    });

    test('weekly on Tuesday and Thursday for five weeks', () {
      final expected = [
        ...inMonth(1997, 9, [2, 4, 9, 11, 16, 18, 23, 25, 30]),
        ...inMonth(1997, 10, [2]),
      ];

      expect(
        days(
            'FREQ=WEEKLY;UNTIL=19971007T000000Z;WKST=SU;BYDAY=TU,TH', utcStart),
        expected,
      );
      expect(
        days('FREQ=WEEKLY;COUNT=10;WKST=SU;BYDAY=TU,TH', start),
        expected,
      );
    });

    test(
        'every other week on Monday, Wednesday and Friday until '
        'December 24, 1997', () {
      expect(
        days(
          'FREQ=WEEKLY;INTERVAL=2;UNTIL=19971224T000000Z;WKST=SU;'
          'BYDAY=MO,WE,FR',
          DateTime.utc(1997, 9, 1, 13),
        ),
        [
          ...inMonth(1997, 9, [1, 3, 5, 15, 17, 19, 29]),
          ...inMonth(1997, 10, [1, 3, 13, 15, 17, 27, 29, 31]),
          ...inMonth(1997, 11, [10, 12, 14, 24, 26, 28]),
          ...inMonth(1997, 12, [8, 10, 12, 22]),
        ],
      );
    });

    test('every other week on Tuesday and Thursday, for 8 occurrences', () {
      expect(
        days('FREQ=WEEKLY;INTERVAL=2;COUNT=8;WKST=SU;BYDAY=TU,TH', start),
        [
          ...inMonth(1997, 9, [2, 4, 16, 18, 30]),
          ...inMonth(1997, 10, [2, 14, 16]),
        ],
      );
    });

    test('monthly on the third-to-the-last day, forever', () {
      expect(
        days('FREQ=MONTHLY;BYMONTHDAY=-3', DateTime(1997, 9, 28, 9),
            to: DateTime(1998, 2, 28)),
        [
          DateTime(1997, 9, 28),
          DateTime(1997, 10, 29),
          DateTime(1997, 11, 28),
          DateTime(1997, 12, 29),
          DateTime(1998, 1, 29),
          DateTime(1998, 2, 26),
        ],
      );
    });

    test('monthly on the 2nd and 15th for 10 occurrences', () {
      expect(days('FREQ=MONTHLY;COUNT=10;BYMONTHDAY=2,15', start), [
        for (final month in [9, 10, 11, 12]) ...inMonth(1997, month, [2, 15]),
        ...inMonth(1998, 1, [2, 15]),
      ]);
    });

    test('monthly on the first and last day for 10 occurrences', () {
      expect(
        days('FREQ=MONTHLY;COUNT=10;BYMONTHDAY=1,-1', DateTime(1997, 9, 30, 9)),
        [
          DateTime(1997, 9, 30),
          ...inMonth(1997, 10, [1, 31]),
          ...inMonth(1997, 11, [1, 30]),
          ...inMonth(1997, 12, [1, 31]),
          ...inMonth(1998, 1, [1, 31]),
          DateTime(1998, 2, 1),
        ],
      );
    });

    test('every 18 months on the 10th to 15th for 10 occurrences', () {
      expect(
        days(
          'FREQ=MONTHLY;INTERVAL=18;COUNT=10;BYMONTHDAY=10,11,12,13,14,15',
          DateTime(1997, 9, 10, 9),
        ),
        [
          ...inMonth(1997, 9, [10, 11, 12, 13, 14, 15]),
          ...inMonth(1999, 3, [10, 11, 12, 13]),
        ],
      );
    });

    test('the week start changes the result', () {
      final start = DateTime(1997, 8, 5, 9);

      expect(
        days('FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=MO', start),
        inMonth(1997, 8, [5, 10, 19, 24]),
      );
      // Not supported, so it must not give the Monday result.
      expect(
        () => days('FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=SU', start),
        throwsUnsupportedError,
      );
    });

    test('an invalid date (February 30) is ignored', () {
      expect(
        days('FREQ=MONTHLY;BYMONTHDAY=15,30;COUNT=5', DateTime(2007, 1, 15, 9)),
        [
          ...inMonth(2007, 1, [15, 30]),
          DateTime(2007, 2, 15),
          ...inMonth(2007, 3, [15, 30]),
        ],
      );
    });
  });

  group('UNTIL', () {
    DateTime? until(String value, DateTime start) =>
        MarkdayRecurrence.fromRRule('FREQ=DAILY;UNTIL=$value', start: start)
            .until;

    /// [date] as an RRULE time in UTC.
    String utcTime(DateTime date) =>
        '${date.toUtc().toIso8601String().substring(0, 19).replaceAll(RegExp('[-:]'), '')}Z';

    test('without a time includes that day', () {
      for (final start in [
        DateTime(1997, 12, 22, 18),
        DateTime.utc(1997, 12, 22, 18),
      ]) {
        expect(
          days('FREQ=DAILY;UNTIL=19971224', start),
          inMonth(1997, 12, [22, 23, 24]),
        );
      }
    });

    test('includes an occurrence that starts at that moment', () {
      final start = DateTime.utc(1997, 12, 22, 13);

      expect(until('19971224T130000Z', start), DateTime(1997, 12, 24));
      expect(until('19971224T125959Z', start), DateTime(1997, 12, 23));
    });

    test('in UTC is converted for a local start', () {
      final start = DateTime(2027, 3, 1, 9);

      expect(
        until(utcTime(DateTime(2027, 3, 20, 9)), start),
        DateTime(2027, 3, 20),
      );
      expect(
        until(utcTime(DateTime(2027, 3, 20, 8, 59, 59)), start),
        DateTime(2027, 3, 19),
      );
    });

    test('without a Z is in the zone of the start', () {
      for (final start in [
        DateTime(2027, 3, 1, 9),
        DateTime.utc(2027, 3, 1, 9),
      ]) {
        expect(until('20270320T090000', start), DateTime(2027, 3, 20));
        expect(until('20270320T085959', start), DateTime(2027, 3, 19));
      }
    });
  });

  test('ignores empty segments and surrounding whitespace', () {
    final start = DateTime(2026, 1, 1, 9);
    final to = DateTime(2026, 1, 10);
    final expected = inMonth(2026, 1, [1, 2, 3]);
    for (final rule in [
      'FREQ=DAILY;COUNT=3;',
      ' FREQ=DAILY;COUNT=3 ',
      'FREQ=DAILY; COUNT=3',
      '  FREQ=DAILY ; COUNT=3 ;  ',
      'FREQ=DAILY;COUNT=3;;',
      'FREQ=DAILY;COUNT=3; ;',
      'FREQ=DAILY; ;COUNT=3',
      ';FREQ=DAILY;COUNT=3',
      '\tFREQ=DAILY;\nCOUNT=3\r\n',
      ' freq=daily; count=3; ',
    ]) {
      expect(days(rule, start, to: to), expected, reason: rule);
    }
    expect(
      days('FREQ=DAILY;', start, to: DateTime(2026, 1, 3)),
      expected,
    );
    expect(
      days(' FREQ=DAILY ', start, to: DateTime(2026, 1, 3)),
      expected,
    );
  });

  test('rejects malformed rules', () {
    for (final rule in [
      '',
      '   ',
      ';',
      ';;;',
      ' ; ; ',
      'COUNT=10',
      'FREQ=',
      'FREQ= ',
      'FREQ = DAILY',
      '=DAILY',
      'FREQ=SOMETIMES',
      'FREQ=DAILY;COUNT=',
      'FREQ=DAILY;=FOO',
      'FREQ=DAILY;FREQ=WEEKLY',
      'FREQ=DAILY;FREQ=WEEKLY;',
      'FREQ=DAILY;COLOR=RED',
      'FREQ=DAILY;INTERVAL=0',
      'FREQ=DAILY;COUNT=ten',
      'FREQ=WEEKLY;BYDAY=XX',
      'FREQ=MONTHLY;BYMONTHDAY=32',
      'FREQ=DAILY;UNTIL=tomorrow',
      'FREQ=DAILY;UNTIL=20270230',
      'FREQ=DAILY;UNTIL=20270320T250000Z',
      'FREQ=DAILY;UNTIL=20270320;COUNT=10',
      // Before the start.
      'FREQ=DAILY;UNTIL=20261231',
      'FREQ=DAILY;UNTIL=20261231;',
    ]) {
      expect(
        () => MarkdayRecurrence.fromRRule(rule, start: DateTime(2027, 1, 1, 9)),
        throwsFormatException,
        reason: rule,
      );
    }
  });

  test('rejects rules it does not support', () {
    for (final rule in [
      'FREQ=YEARLY',
      ' FREQ=YEARLY; ',
      'FREQ=DAILY;BYMONTH=1',
      'FREQ=DAILY; BYMONTH=1;',
      'FREQ=DAILY;BYDAY=MO',
      'FREQ=MONTHLY;BYDAY=1FR',
      'FREQ=WEEKLY;BYDAY=1FR',
      'FREQ=MONTHLY;BYDAY=MO,TU;BYSETPOS=-1',
    ]) {
      expect(
        () => MarkdayRecurrence.fromRRule(rule, start: DateTime(2027, 1, 1, 9)),
        throwsUnsupportedError,
        reason: rule,
      );
    }
  });
}
