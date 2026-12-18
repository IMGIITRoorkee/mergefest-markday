import 'package:flutter/widgets.dart';

import 'markday_recurrence.dart';

class MarkdayEvent {
  const MarkdayEvent({
    required this.title,
    required this.date,
    this.color,
    this.description,
    this.recurrence,
    this.group,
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

  /// Optional row label in [MarkdayTimeline], such as a company or room name.
  ///
  /// Events without a group share a single row at the bottom.
  final String? group;
}
