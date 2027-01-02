import 'package:flutter/widgets.dart';

import 'markday_recurrence.dart';

class MarkdayEvent {
  const MarkdayEvent({
    required this.title,
    required this.date,
    this.end,
    this.color,
    this.description,
    this.url,
    this.recurrence,
    this.group,
    this.isDeadline = false,
    this.id,
    this.isAllDay = false,
  });

  /// Optional stable identifier for this event, such as the ID from your server.
  ///
  /// A `null` or empty string (`""`) is treated as no ID. When set,
  /// `eventsToIcs` derives the event's `UID` from it so edits keep the same
  /// `UID`.
  ///
  /// With `eventLoader`, events with the same ID are treated as the same event:
  /// the copy from the newer load wins across cached months, and within the
  /// month it was loaded for, a loaded copy replaces one in
  /// [MarkdayCalendar.events] with the same ID (including any unsaved local
  /// edit).
  final String? id;

  final String title;

  /// Only the day is used to place the marker; the time is kept for display.
  ///
  /// For a recurring event this is the start of the series.
  final DateTime date;

  /// When the event ends, or null for a single-day event.
  ///
  /// An end at midnight (`00:00`) finishes at the close of the previous day;
  /// an end before [date] is treated as ending at [date].
  ///
  /// Ignored when [isDeadline] is `true`, since a deadline is due at [date]
  /// rather than spanning a range of time.
  final DateTime? end;

  /// Falls back to the theme's primary colour.
  final Color? color;

  final String? description;

  /// Optional link associated with this event, such as an assessment or call.
  ///
  /// Apps decide how to open it when the user taps the event row.
  final Uri? url;

  /// How the event repeats, or null if it happens once.
  final MarkdayRecurrence? recurrence;

  /// Optional row label in [MarkdayTimeline], such as a company or room name.
  ///
  /// Events without a group share a single row at the bottom.
  final String? group;

  final bool isDeadline;
  final bool isAllDay;
}
