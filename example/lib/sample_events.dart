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
    ),
    MarkdayEvent(
      title: 'Acme Corp online assessment',
      date: day(1, 18),
      color: assessmentColor,
      description: '90 minutes, 3 coding questions',
    ),
    MarkdayEvent(
      title: 'Globex aptitude test',
      date: day(3, 11),
      color: testColor,
      description: 'Lecture Hall Complex, room L-1',
    ),
    MarkdayEvent(
      title: 'Globex online assessment',
      date: day(3, 17),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Globex resume deadline',
      date: day(3, 23, 59),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Initech pre-placement talk',
      date: day(5, 16),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Acme Corp interviews',
      date: day(8, 9),
      color: interviewColor,
      description: 'Shortlist out the evening before',
    ),
    MarkdayEvent(
      title: 'Umbrella Labs resume deadline',
      date: day(8, 23, 59),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Umbrella Labs online assessment',
      date: day(8, 20),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Hooli coding round',
      date: day(8, 14),
      color: testColor,
    ),
    // A busy day with more events than dots.
    MarkdayEvent(
      title: 'Stark Industries resume deadline',
      date: day(10, 8),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Stark Industries aptitude test',
      date: day(10, 10),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises online assessment',
      date: day(10, 12),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises coding round',
      date: day(10, 14, 30),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Stark Industries interviews',
      date: day(10, 16),
      color: interviewColor,
    ),
    MarkdayEvent(
      title: 'Wayne Enterprises interviews',
      date: day(10, 18),
      color: interviewColor,
    ),
    MarkdayEvent(
      title: 'Globex interviews',
      date: day(12, 10),
      color: interviewColor,
    ),
    MarkdayEvent(
      title: 'Initech online assessment',
      date: day(19, 18, 30),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Hooli interviews',
      date: day(26, 9, 30),
      color: interviewColor,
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
      date: day(1, 9),
      end: day(3, 18),
      color: interviewColor,
      description: '3-day campus hiring drive',
    ),
    MarkdayEvent(
      title: 'Globex bootcamp',
      date: day(2, 10),
      end: day(5, 17),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Umbrella hackathon',
      date: day(2, 14),
      end: day(4, 20),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Acme sprint',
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

/// A busy week around [today] for the week view, with end times.
///
/// Separate from [sampleEvents], as the drives there last for days, and would
/// fill the whole height of each day.
List<MarkdayEvent> busyWeekEvents(DateTime today) {
  // Day 0 is Monday.
  DateTime at(int day, int hour, [int minute = 0]) => DateTime(today.year,
      today.month, today.day - (today.weekday - 1) + day, hour, minute);

  return [
    // Repeats, so it's in the weeks before and after too.
    MarkdayEvent(
      title: 'Aptitude practice',
      date: at(-28, 8),
      end: at(-28, 9),
      color: testColor,
      description: 'Every weekday',
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        weekdays: {1, 2, 3, 4, 5},
      ),
    ),
    // Two that overlap.
    MarkdayEvent(
      title: 'Acme Corp online assessment',
      date: at(0, 10),
      end: at(0, 11, 30),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Globex pre-placement talk',
      date: at(0, 11),
      end: at(0, 12, 30),
      color: interviewColor,
    ),
    // A chain: the first and last don't overlap, but both overlap the middle.
    MarkdayEvent(
      title: 'Initech group discussion',
      date: at(1, 10),
      end: at(1, 11, 30),
      color: interviewColor,
    ),
    MarkdayEvent(
      title: 'Hooli coding round',
      date: at(1, 11),
      end: at(1, 13),
      color: assessmentColor,
    ),
    MarkdayEvent(
      title: 'Globex aptitude test',
      date: at(1, 12),
      end: at(1, 14),
      color: testColor,
    ),
    // These touch, so they don't overlap.
    MarkdayEvent(
      title: 'Acme Corp interview 1',
      date: at(2, 10),
      end: at(2, 11),
      color: interviewColor,
    ),
    MarkdayEvent(
      title: 'Acme Corp interview 2',
      date: at(2, 11),
      end: at(2, 12),
      color: assessmentColor,
    ),
    // Five minutes long, with another right after it.
    MarkdayEvent(
      title: 'Collect ID card',
      date: at(3, 10),
      end: at(3, 10, 5),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Umbrella Labs test',
      date: at(3, 10, 5),
      end: at(3, 11),
      color: testColor,
    ),
    MarkdayEvent(
      title: 'Overnight hackathon',
      date: at(3, 20),
      end: at(4, 6),
      color: const Color(0xFF00796B),
    ),
    // Four at once.
    for (final (i, company)
        in ['Acme Corp', 'Globex', 'Initech', 'Hooli'].indexed)
      MarkdayEvent(
        title: '$company interviews',
        date: at(4, 10, i * 15),
        end: at(4, 12, i * 15),
        color: [interviewColor, assessmentColor, testColor, deadlineColor][i],
      ),
    // No end.
    MarkdayEvent(
      title: 'Initech resume deadline',
      date: at(5, 12),
      color: deadlineColor,
    ),
    MarkdayEvent(
      title: 'Hooli resume deadline',
      date: at(6, 23, 59),
      color: deadlineColor,
    ),
  ];
}
