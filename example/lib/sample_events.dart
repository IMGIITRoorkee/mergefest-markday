// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

enum SampleEventType {
  assessment('Online assessment', Color(0xFF3F51B5)),
  test('Test', Color(0xFFF57C00)),
  interview('Interview', Color(0xFF2E7D32)),
  deadline('Deadline', Color(0xFFC62828));

  const SampleEventType(this.label, this.color);

  final String label;
  final Color color;
}

// Dates are relative to today so there is always something upcoming.
// All the companies are made up.
List<MarkdayEvent> sampleEvents(DateTime today) {
  DateTime day(int offset, [int hour = 10, int minute = 0]) =>
      DateTime(today.year, today.month, today.day + offset, hour, minute);

  // Day 0 is the Monday of this week.
  DateTime thisWeek(int day, int hour, [int minute = 0]) => DateTime(today.year,
      today.month, today.day - (today.weekday - 1) + day, hour, minute);

  return [
    MarkdayEvent(
      id: 'acme-resume-deadline',
      title: 'Acme Corp resume deadline',
      date: day(-3, 23, 59),
      color: SampleEventType.deadline.color,
      group: 'Acme Corp',
      isDeadline: true,
    ),
    MarkdayEvent(
      title: 'Soylent registration deadline',
      date: day(0, 0, 1),
      color: SampleEventType.deadline.color,
      description: 'Form closed after midnight',
      group: 'Soylent',
      isDeadline: true,
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises form deadline',
      date: day(0, 23, 59),
      color: SampleEventType.deadline.color,
      description: 'Upload PDF resume on portal',
      group: 'Wayne Enterprises',
      isDeadline: true,
    ),
    MarkdayEvent(
      id: 'acme-online-assessment',
      title: 'Acme Corp online assessment',
      date: day(1, 18),
      color: SampleEventType.assessment.color,
      description: '90 minutes, 3 coding questions',
      url: Uri.parse('https://example.com'),
      group: 'Acme Corp',
    ),
    MarkdayEvent(
      id: 'campus-placement-holiday',
      title: 'Campus placement holiday',
      date: day(3, 0),
      isAllDay: true,
      color: SampleEventType.deadline.color,
      description: 'No classes scheduled',
    ),
    MarkdayEvent(
      id: 'globex-aptitude-test',
      title: 'Globex aptitude test',
      date: day(3, 11),
      color: SampleEventType.test.color,
      description: 'Lecture Hall Complex, room L-1',
      group: 'Globex',
    ),
    MarkdayEvent(
      id: 'globex-online-assessment',
      title: 'Globex online assessment',
      date: day(3, 17),
      color: SampleEventType.assessment.color,
      group: 'Globex',
    ),
    MarkdayEvent(
      id: 'globex-resume-deadline',
      title: 'Globex resume deadline',
      date: day(3, 23, 59),
      color: SampleEventType.deadline.color,
      group: 'Globex',
      isDeadline: true,
    ),
    MarkdayEvent(
      id: 'initech-ppt',
      title: 'Initech pre-placement talk',
      date: day(5, 16),
      color: SampleEventType.test.color,
      group: 'Initech',
    ),
    MarkdayEvent(
      id: 'acme-interviews',
      title: 'Acme Corp interviews',
      date: day(8, 9),
      color: SampleEventType.interview.color,
      description: 'Shortlist out the evening before',
      group: 'Acme Corp',
    ),
    MarkdayEvent(
      id: 'umbrella-resume-deadline',
      title: 'Umbrella Labs resume deadline',
      date: day(8, 23, 59),
      color: SampleEventType.deadline.color,
      group: 'Umbrella Labs',
      isDeadline: true,
    ),
    MarkdayEvent(
      id: 'umbrella-online-assessment',
      title: 'Umbrella Labs online assessment',
      date: day(8, 20),
      color: SampleEventType.assessment.color,
      group: 'Umbrella Labs',
    ),
    MarkdayEvent(
      id: 'hooli-coding-round',
      title: 'Hooli coding round',
      date: day(8, 14),
      color: SampleEventType.test.color,
      group: 'Hooli',
    ),
    // A busy day with more events than dots.
    MarkdayEvent(
      id: 'stark-resume-deadline',
      title: 'Stark Industries resume deadline',
      date: day(10, 8),
      color: SampleEventType.deadline.color,
      group: 'Stark Industries',
      isDeadline: true,
    ),
    MarkdayEvent(
      id: 'stark-aptitude-test',
      title: 'Stark Industries aptitude test',
      date: day(10, 10),
      color: SampleEventType.test.color,
      group: 'Stark Industries',
    ),
    MarkdayEvent(
      id: 'wayne-online-assessment',
      title: 'Wayne Enterprises online assessment',
      date: day(10, 12),
      color: SampleEventType.assessment.color,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      id: 'wayne-coding-round',
      title: 'Wayne Enterprises coding round',
      date: day(10, 14, 30),
      color: SampleEventType.test.color,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      id: 'stark-interviews',
      title: 'Stark Industries interviews',
      date: day(10, 16),
      color: SampleEventType.interview.color,
      group: 'Stark Industries',
    ),
    MarkdayEvent(
      id: 'wayne-interviews',
      title: 'Wayne Enterprises interviews',
      date: day(10, 18),
      color: SampleEventType.interview.color,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      id: 'globex-interviews',
      title: 'Globex interviews',
      date: day(12, 10),
      color: SampleEventType.interview.color,
      group: 'Globex',
    ),
    MarkdayEvent(
      id: 'initech-online-assessment',
      title: 'Initech online assessment',
      date: day(19, 18, 30),
      color: SampleEventType.assessment.color,
      group: 'Initech',
    ),
    MarkdayEvent(
      id: 'hooli-interviews',
      title: 'Hooli interviews',
      date: day(26, 9, 30),
      color: SampleEventType.interview.color,
      group: 'Hooli',
    ),
    MarkdayEvent(
      id: 'algorithms-class-test',
      title: 'Algorithms class test',
      date: day(-14, 9),
      color: SampleEventType.test.color,
      description: 'Every week',
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    ),
    MarkdayEvent(
      id: 'daily-coding-round',
      title: 'Daily coding round',
      date: day(10, 21),
      color: SampleEventType.assessment.color,
      description: '10 rounds, with one day off',
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        count: 11,
        skipDates: {day(15)},
      ),
    ),
    MarkdayEvent(
      id: 'initech-hiring-drive',
      title: 'Initech hiring drive',
      group: 'Initech',
      date: day(1, 9),
      end: day(3, 18),
      color: SampleEventType.interview.color,
      description: '3-day campus hiring drive',
    ),
    MarkdayEvent(
      id: 'globex-bootcamp',
      title: 'Globex bootcamp',
      group: 'Globex',
      date: day(2, 10),
      end: day(5, 17),
      color: SampleEventType.assessment.color,
    ),
    MarkdayEvent(
      id: 'umbrella-hackathon',
      title: 'Umbrella hackathon',
      group: 'Umbrella Labs',
      date: day(2, 14),
      end: day(4, 20),
      color: SampleEventType.test.color,
    ),
    MarkdayEvent(
      id: 'acme-sprint',
      title: 'Acme sprint',
      group: 'Acme Corp',
      date: day(12, 9),
      end: day(18, 18),
      color: SampleEventType.deadline.color,
    ),
    MarkdayEvent(
      id: 'winter-camp',
      title: 'Winter camp',
      date: DateTime(today.year, today.month + 1, 0, 9),
      end: DateTime(today.year, today.month + 1, 3, 18),
      color: SampleEventType.test.color,
    ),

    // A busy week, Monday to Sunday, for the week view. Events that last a
    // day or more, like the drives above, sit in the strip above its hours.
    MarkdayEvent(
      id: 'aptitude-practice',
      title: 'Aptitude practice',
      date: thisWeek(-7, 8),
      end: thisWeek(-7, 9),
      color: SampleEventType.test.color,
      description: 'Every weekday for three weeks',
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {1, 2, 3, 4, 5},
        count: 15,
      ),
    ),
    // Two that overlap.
    MarkdayEvent(
      id: 'soylent-online-assessment',
      title: 'Soylent online assessment',
      date: thisWeek(0, 10),
      end: thisWeek(0, 11, 30),
      color: SampleEventType.assessment.color,
    ),
    MarkdayEvent(
      id: 'globex-ppt',
      title: 'Globex pre-placement talk',
      date: thisWeek(0, 11),
      end: thisWeek(0, 12, 30),
      color: SampleEventType.interview.color,
    ),
    // A chain: the first and last don't overlap, but both overlap the middle.
    MarkdayEvent(
      id: 'initech-group-discussion',
      title: 'Initech group discussion',
      date: thisWeek(1, 10),
      end: thisWeek(1, 11, 30),
      color: SampleEventType.interview.color,
    ),
    MarkdayEvent(
      id: 'hooli-pair-programming',
      title: 'Hooli pair programming round',
      date: thisWeek(1, 11),
      end: thisWeek(1, 13),
      color: SampleEventType.assessment.color,
    ),
    MarkdayEvent(
      id: 'initech-aptitude-test',
      title: 'Initech aptitude test',
      date: thisWeek(1, 12),
      end: thisWeek(1, 14),
      color: SampleEventType.test.color,
    ),
    // These touch, so they don't overlap.
    MarkdayEvent(
      id: 'acme-interview-1',
      title: 'Acme Corp interview 1',
      date: thisWeek(2, 10),
      end: thisWeek(2, 11),
      color: SampleEventType.interview.color,
    ),
    MarkdayEvent(
      id: 'acme-interview-2',
      title: 'Acme Corp interview 2',
      date: thisWeek(2, 11),
      end: thisWeek(2, 12),
      color: SampleEventType.interview.color,
    ),
    // Five minutes long, with another right after it.
    MarkdayEvent(
      id: 'collect-id-card',
      title: 'Collect ID card',
      date: thisWeek(3, 10),
      end: thisWeek(3, 10, 5),
      color: SampleEventType.deadline.color,
    ),
    MarkdayEvent(
      id: 'umbrella-test',
      title: 'Umbrella Labs test',
      date: thisWeek(3, 10, 5),
      end: thisWeek(3, 11),
      color: SampleEventType.test.color,
    ),
    // Over midnight, but shorter than a day, so it stays in the hours.
    MarkdayEvent(
      id: 'overnight-hackathon',
      title: 'Overnight hackathon',
      date: thisWeek(3, 20),
      end: thisWeek(4, 6),
      color: SampleEventType.test.color,
    ),
    // Four at once.
    for (final (i, company)
        in ['Acme Corp', 'Globex', 'Initech', 'Hooli'].indexed)
      MarkdayEvent(
        id: 'final-interview-${company.toLowerCase().replaceAll(' ', '-')}',
        title: '$company final interviews',
        date: thisWeek(4, 10, i * 15),
        end: thisWeek(4, 12, i * 15),
        color: SampleEventType.values[i].color,
      ),
    // No end.
    MarkdayEvent(
      id: 'initech-resume-deadline',
      title: 'Initech resume deadline',
      date: thisWeek(5, 12),
      color: SampleEventType.deadline.color,
      isDeadline: true,
    ),
    MarkdayEvent(
      id: 'hooli-resume-deadline',
      title: 'Hooli resume deadline',
      date: thisWeek(6, 23, 59),
      color: SampleEventType.deadline.color,
      isDeadline: true,
    ),
  ];
}
