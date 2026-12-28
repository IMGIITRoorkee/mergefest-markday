import '../color_contrast.dart';
import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';

/// The list of one day's events, by time of day.
class MarkdayDayEvents extends StatelessWidget {
  const MarkdayDayEvents({
    super.key,
    required this.day,
    required this.events,
    this.eventBuilder,
    this.onUrlTap,
    this.emptyState = const Text('Nothing on this day.'),
    this.allDayLabel = 'All day',
  });

  final DateTime day;

  /// The events on [day]; they are not filtered by date.
  final List<MarkdayEvent> events;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

  /// Called when the user taps an event with a URL.
  ///
  /// The app decides how to open the URL. This package does not depend on
  /// a URL-launching plugin.
  final void Function(Uri url)? onUrlTap;

  /// Shown when [events] is empty.
  final Widget emptyState;

  /// Label shown for all-day events instead of a clock time.
  final String allDayLabel;

  // A selection can contain the same series more than once. Match each row
  // to a distinct start, preferring the newest when repeats overlap.
  List<MarkdayOccurrence> _occurrences() {
    final remaining = <MarkdayEvent, List<MarkdayOccurrence>>{};
    return events.map((event) {
      if (event.recurrence != null) {
        final matches = remaining.putIfAbsent(
            event, () => overlappingOccurrences(event, day, day).toList());
        if (matches.isNotEmpty) return matches.removeLast();
      }
      return MarkdayOccurrence(event, event.date, event.date);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => DayOccurrenceList(
        day: day,
        occurrences: _occurrences(),
        onUrlTap: onUrlTap,
        emptyState: emptyState,
        allDayLabel: allDayLabel,
        itemBuilder: eventBuilder == null
            ? null
            : (context, item) => eventBuilder!(context, item.event),
      );
}

/// Shared by the day list and the agenda, which knows each actual start.
class DayOccurrenceList extends StatelessWidget {
  const DayOccurrenceList({
    super.key,
    required this.day,
    required this.occurrences,
    required this.itemBuilder,
    this.onUrlTap,
    this.emptyState = const SizedBox.shrink(),
    this.allDayLabel = 'All day',
  });

  final DateTime day;
  final List<MarkdayOccurrence> occurrences;
  final Widget Function(BuildContext, MarkdayOccurrence)? itemBuilder;
  final void Function(Uri url)? onUrlTap;
  final Widget emptyState;
  final String allDayLabel;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final sorted = [...occurrences]..sort((a, b) {
        if (a.event.isAllDay != b.event.isAllDay) {
          return a.event.isAllDay ? -1 : 1;
        }
        return compareTimeOfDay(a.start, b.start);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.formatFullDate(day),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (sorted.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: emptyState),
        for (final item in sorted)
          itemBuilder?.call(context, item) ??
              _EventTile(
                  item: item,
                  day: day,
                  onUrlTap: onUrlTap,
                  allDayLabel: allDayLabel),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(
      {required this.item,
      required this.day,
      this.onUrlTap,
      this.allDayLabel = 'All day'});

  final MarkdayOccurrence item;
  final DateTime day;
  final void Function(Uri url)? onUrlTap;
  final String allDayLabel;

  /// The event's dates, like "Dec 21 – Dec 23", if it started before [day]
  /// and is still on; otherwise null.
  String? _dates(MaterialLocalizations localizations) {
    final start = item.start;
    final shown = dayNumber(day);
    if (dayNumber(start) >= shown) return null;
    final lastDay = lastCoveredDayNumber(start, item.end);
    if (lastDay < shown) return null;
    final last = dayFromNumber(lastDay);
    return '${localizations.formatShortMonthDay(start)} – '
        '${localizations.formatShortMonthDay(last)}';
  }

  String _timeLabel(MaterialLocalizations localizations) {
    if (item.event.isAllDay) {
      final start = item.start;
      final lastDay = lastCoveredDayNumber(start, item.end);
      if (lastDay == dayNumber(start)) return allDayLabel;
      final last = dayFromNumber(lastDay);
      return '$allDayLabel · ${localizations.formatShortMonthDay(start)} – ${localizations.formatShortMonthDay(last)}';
    }
    final ongoing = _dates(localizations);
    if (ongoing != null) return ongoing;

    final start = item.start;
    final startTime =
        localizations.formatTimeOfDay(TimeOfDay.fromDateTime(start));
    final end = item.end;
    if (end == null || !end.isAfter(start)) return startTime;

    final lastDay = lastCoveredDayNumber(start, end);
    if (lastDay == dayNumber(start)) {
      if (isMidnight(start) && isMidnight(end)) {
        return localizations.formatShortMonthDay(start);
      }
      final endTime =
          localizations.formatTimeOfDay(TimeOfDay.fromDateTime(end));
      return '$startTime – $endTime';
    }

    final last = dayFromNumber(lastDay);
    if (isMidnight(end)) {
      if (isMidnight(start)) {
        return '${localizations.formatShortMonthDay(start)} – '
            '${localizations.formatShortMonthDay(last)}';
      }
      return '$startTime – ${localizations.formatShortMonthDay(last)}';
    }

    final endTime = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(end));
    return '$startTime – ${localizations.formatShortMonthDay(end)}, $endTime';
  }

  @override
  Widget build(BuildContext context) {
    final event = item.event;
    final localizations = MaterialLocalizations.of(context);
    final time = _timeLabel(localizations);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: event.url != null && onUrlTap != null
          ? () => onUrlTap!(event.url!)
          : null,
      trailing: event.url != null && onUrlTap != null
          ? const Tooltip(
              message: 'Event link',
              child: Icon(Icons.link),
            )
          : null,
      leading: CircleAvatar(
        radius: 6,
        backgroundColor: ensureVisibleColor(
          event.color ?? Theme.of(context).colorScheme.primary,
          Theme.of(context).colorScheme.surface,
        ),
      ),
      title: Text(event.title),
      subtitle: Text(
        [time, if (event.description != null) event.description!].join(' · '),
      ),
    );
  }
}
