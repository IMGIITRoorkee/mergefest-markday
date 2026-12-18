import 'date_utils.dart';
import 'markday_event.dart';
import 'recurrence.dart';

/// An event found by [searchEvents], and when that occurrence starts.
class MarkdayEventMatch {
  const MarkdayEventMatch({required this.event, required this.date});

  final MarkdayEvent event;

  /// When this occurrence starts: [MarkdayEvent.date] for an event that
  /// happens once, or the date and time of one occurrence of a recurring one.
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is MarkdayEventMatch &&
      identical(other.event, event) &&
      other.date == date;

  @override
  int get hashCode => Object.hash(identityHashCode(event), date);

  @override
  String toString() => 'MarkdayEventMatch(${event.title}, $date)';
}

/// The events whose title or description contain every word of [query],
/// ignoring case, for each time they happen from [firstDay] to [lastDay],
/// soonest first.
///
/// "acme interview" finds "Acme Corp interviews": each word only has to
/// appear somewhere, in any order and as part of a longer word.
///
/// - A recurring event is found once for each occurrence in the range.
/// - A multi-day event is found once, at its start, even when it started
///   before [firstDay] and is still going on.
/// - A query with no words finds nothing.
///
/// Both days are included in full; their times are ignored. Matches on the
/// same day are ordered by time, then by title.
List<MarkdayEventMatch> searchEvents(
  Iterable<MarkdayEvent> events,
  String query, {
  required DateTime firstDay,
  required DateTime lastDay,
}) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty || dayNumber(lastDay) < dayNumber(firstDay)) {
    return const [];
  }

  final matches = <MarkdayEventMatch>[];
  for (final event in events) {
    final text = '${event.title}\n${event.description ?? ''}'.toLowerCase();
    if (!words.every(text.contains)) continue;
    // Look back far enough to catch an occurrence that started earlier and
    // still covers the first day.
    final extraDays = eventSpanDays(event.date, event.end) - 1;
    final from = dayFromNumber(dayNumber(firstDay) - extraDays);
    for (final date in occurrencesBetween(event, from, lastDay)) {
      matches.add(MarkdayEventMatch(event: event, date: date));
    }
  }

  matches.sort((a, b) {
    final byDay = dayNumber(a.date).compareTo(dayNumber(b.date));
    if (byDay != 0) return byDay;
    final byTime = compareTimeOfDay(a.date, b.date);
    if (byTime != 0) return byTime;
    return a.event.title.compareTo(b.event.title);
  });
  return matches;
}
