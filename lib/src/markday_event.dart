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
  });

  final String title;

  /// Only the day is used to place the marker; the time is kept for display.
  ///
  /// For a recurring event this is the start of the series.
  final DateTime date;

  final DateTime? end;

  /// Falls back to the theme's primary colour.
  final Color? color;

  final String? description;

  /// How the event repeats, or null if it happens once.
  final MarkdayRecurrence? recurrence;
}
