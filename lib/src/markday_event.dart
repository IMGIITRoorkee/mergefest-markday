import 'package:flutter/widgets.dart';

import 'markday_recurrence.dart';

class MarkdayEvent {
  const MarkdayEvent({
    required this.title,
    required this.date,
    this.end,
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

  /// When the event ends, or null for a single-day event.
  ///
  /// An end at midnight (`00:00`) finishes at the close of the previous day;
  /// an end before [date] is treated as ending at [date].
  final DateTime? end;

  /// Falls back to the theme's primary colour.
  final Color? color;

  final String? description;

  /// How the event repeats, or null if it happens once.
  final MarkdayRecurrence? recurrence;

  /// Whether the event belongs to a date rather than a moment.
  ///
  /// Only the year, month and day of [date] and [end] are used, exactly as
  /// given, with no time zone conversion, even if they are in UTC.
  final bool isAllDay;
}
