import 'date_utils.dart';
import 'markday_event.dart';

/// An event's times on the clock of the person looking at the calendar.
///
/// Everything that places or shows an event uses these instead of
/// [MarkdayEvent.date] and [MarkdayEvent.end], so a time in UTC lands on the
/// day it happens in the device's time zone. See [viewerTime].
extension EventClock on MarkdayEvent {
  DateTime get shownDate => viewerTime(date);

  DateTime? get shownEnd {
    final eventEnd = end;
    return eventEnd == null ? null : viewerTime(eventEnd);
  }
}
