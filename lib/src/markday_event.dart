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
    this.id,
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
  /// The event goes on the day it happens for the person looking at the
  /// calendar, in the device's time zone. A time in UTC, such as the
  /// `2026-12-15T20:00:00Z` that many servers send (`DateTime.parse` gives a
  /// UTC [DateTime] for a string that ends in `Z`), is converted first: in
  /// India that is 1:30 am on 16 December, so the event is on the 16th and
  /// shows 1:30 am. A time that isn't in UTC, like `DateTime(2026, 12, 15, 20)`
  /// is already on that clock and stays where it is.
  ///
  /// For a recurring event this is the start of the series. A series that
  /// starts in UTC is worked out in UTC, where its rule is written, and each
  /// occurrence is then converted, so a weekly event keeps its UTC weekday and
  /// follows daylight saving.
  final DateTime date;

  /// When the event ends, or null for a single-day event.
  ///
  /// An end at midnight (`00:00`) finishes at the close of the previous day;
  /// an end before [date] is treated as ending at [date]. Both are judged on
  /// the clock described at [date], so a UTC end is converted too.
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
}
