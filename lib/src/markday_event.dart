import 'package:flutter/widgets.dart';

import 'markday_recurrence.dart';

class MarkdayEvent {
  const MarkdayEvent({
    required this.title,
    required this.date,
    this.color,
    this.description,
    this.recurrence,
    this.isAllDay = false,
  });

  final String title;

  /// Only the day is used to place the marker; the time is kept for display.
  ///
  /// For a recurring event this is the start of the series.
  final DateTime date;

  /// Falls back to the theme's primary colour.
  final Color? color;

  final String? description;

  /// How the event repeats, or null if it happens once.
  final MarkdayRecurrence? recurrence;

  /// Whether the event belongs to a date rather than a moment.
  ///
  /// Only the year, month and day of [date] are used, exactly as given, with
  /// no time zone conversion, even if [date] is in UTC.
  final bool isAllDay;
}
