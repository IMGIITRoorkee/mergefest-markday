import 'date_utils.dart';
import 'event_clock.dart';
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
/// "acme interview" finds "Acme Corp interviews": the words can be in any
/// order, and each one has to be the start of a word, so "oa" finds
/// "OA round" but not "board".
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
      .map(_wordStart)
      .toList();
  if (words.isEmpty || dayNumber(lastDay) < dayNumber(firstDay)) {
    return const [];
  }

  final matches = <MarkdayEventMatch>[];
  for (final event in events) {
    final text = '${event.title}\n${event.description ?? ''}'.toLowerCase();
    if (!words.every((word) => word.hasMatch(text))) continue;
    // Look back far enough to catch an occurrence that started earlier and
    // still covers the first day.
    final extraDays = eventSpanDays(event.shownDate, event.shownEnd) - 1;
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

/// Matches [word] at the start of a word, in any script.
///
/// A [word] that starts with a symbol, like ".net", can match anywhere.
RegExp _wordStart(String word) {
  const letter = r'[\p{L}\p{M}\p{N}]';
  final startsWithLetter = RegExp('^$letter', unicode: true).hasMatch(word);
  final before = startsWithLetter ? r'(?:^|[^\p{L}\p{M}\p{N}])' : '';
  return RegExp('$before${RegExp.escape(word)}', unicode: true);
}
