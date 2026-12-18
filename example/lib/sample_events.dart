// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

const assessmentColor = Color(0xFF3F51B5);
const testColor = Color(0xFFF57C00);
const interviewColor = Color(0xFF2E7D32);
const deadlineColor = Color(0xFFC62828);

// Dates are relative to today so there is always something upcoming.
// All the companies are made up.
List<MarkdayEvent> sampleEvents(DateTime today) {
  DateTime day(int offset, [int hour = 10, int minute = 0]) =>
      DateTime(today.year, today.month, today.day + offset, hour, minute);

  return [
    MarkdayEvent(
      title: 'Acme Corp resume deadline',
      date: day(-3, 23, 59),
      color: deadlineColor,
      group: 'Acme Corp',
    ),
    MarkdayEvent(
      title: 'Acme Corp online assessment',
      date: day(1, 18),
      color: assessmentColor,
      description: '90 minutes, 3 coding questions',
      group: 'Acme Corp',
    ),
    MarkdayEvent(
      title: 'Globex aptitude test',
      date: day(3, 11),
      color: testColor,
      description: 'Lecture Hall Complex, room L-1',
      group: 'Globex',
    ),
    MarkdayEvent(
      title: 'Globex online assessment',
      date: day(3, 17),
      color: assessmentColor,
      group: 'Globex',
    ),
    MarkdayEvent(
      title: 'Globex resume deadline',
      date: day(3, 23, 59),
      color: deadlineColor,
      group: 'Globex',
    ),
    MarkdayEvent(
      title: 'Initech pre-placement talk',
      date: day(5, 16),
      color: testColor,
      group: 'Initech',
    ),
    MarkdayEvent(
      title: 'Acme Corp interviews',
      date: day(8, 9),
      color: interviewColor,
      description: 'Shortlist out the evening before',
      group: 'Acme Corp',
    ),
    MarkdayEvent(
      title: 'Umbrella Labs resume deadline',
      date: day(8, 23, 59),
      color: deadlineColor,
      group: 'Umbrella Labs',
    ),
    MarkdayEvent(
      title: 'Umbrella Labs online assessment',
      date: day(8, 20),
      color: assessmentColor,
      group: 'Umbrella Labs',
    ),
    MarkdayEvent(
      title: 'Hooli coding round',
      date: day(8, 14),
      color: testColor,
      group: 'Hooli',
    ),
    // A busy day with more events than dots.
    MarkdayEvent(
      title: 'Stark Industries resume deadline',
      date: day(10, 8),
      color: deadlineColor,
      group: 'Stark Industries',
    ),
    MarkdayEvent(
      title: 'Stark Industries aptitude test',
      date: day(10, 10),
      color: testColor,
      group: 'Stark Industries',
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises online assessment',
      date: day(10, 12),
      color: assessmentColor,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises coding round',
      date: day(10, 14, 30),
      color: testColor,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      title: 'Stark Industries interviews',
      date: day(10, 16),
      color: interviewColor,
      group: 'Stark Industries',
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises interviews',
      date: day(10, 18),
      color: interviewColor,
      group: 'Wayne Enterprises',
    ),
    MarkdayEvent(
      title: 'Globex interviews',
      date: day(12, 10),
      color: interviewColor,
      group: 'Globex',
    ),
    MarkdayEvent(
      title: 'Initech online assessment',
      date: day(19, 18, 30),
      color: assessmentColor,
      group: 'Initech',
    ),
    MarkdayEvent(
      title: 'Hooli interviews',
      date: day(26, 9, 30),
      color: interviewColor,
      group: 'Hooli',
    ),
    MarkdayEvent(
      title: 'Algorithms class test',
      date: day(-14, 9),
      color: testColor,
      description: 'Every week',
      recurrence: MarkdayRecurrence(frequency: MarkdayFrequency.weekly),
    ),
    MarkdayEvent(
      title: 'Daily coding round',
      date: day(10, 21),
      color: assessmentColor,
      description: '10 rounds, with one day off',
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.daily,
        count: 11,
        skipDates: {day(15)},
      ),
    ),
    MarkdayEvent(
      title: 'Initech hiring drive',
      group: 'Initech',
      date: day(1, 9),
      end: day(3, 18),
      color: interviewColor,
      description: '3-day campus hiring drive',
    ),
    MarkdayEvent(
      title: 'Globex bootcamp',
      group: 'Globex',
      date: day(2, 10),
      end: day(5, 17),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Umbrella hackathon',
      group: 'Umbrella Labs',
      date: day(2, 14),
      end: day(4, 20),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Acme sprint',
      group: 'Acme Corp',
      date: day(12, 9),
      end: day(18, 18),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Winter camp',
      date: DateTime(today.year, today.month + 1, 0, 9),
      end: DateTime(today.year, today.month + 1, 3, 18),
      color: const Color(0xFF00796B),
    ),
  ];
}
