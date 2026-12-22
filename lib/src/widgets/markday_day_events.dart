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

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    // Not by the full date, as a recurring event keeps the date it started on.
    final sorted = [...events]
      ..sort((a, b) => compareTimeOfDay(a.date, b.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.formatFullDate(day),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (sorted.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: emptyState),
        for (final event in sorted)
          eventBuilder?.call(context, event) ??
              _EventTile(event: event, day: day, onUrlTap: onUrlTap),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.day,
    this.onUrlTap,
  });
  final MarkdayEvent event;
  final DateTime day;
  final void Function(Uri url)? onUrlTap;

  /// The event's dates, like "Dec 21 – Dec 23", if it started before [day]
  /// and is still on; otherwise null.
  String? _dates(MaterialLocalizations localizations) {
    final extraDays = eventSpanDays(event.date, event.end) - 1;
    if (extraDays == 0) return null;

    // Only starts in this window can cover the displayed day. Prefer the
    // newest occurrence if two overlap, keeping the time on their start day.
    final first = dayFromNumber(dayNumber(day) - extraDays);
    final start = occurrencesBetween(event, first, day).lastOrNull;
    if (start == null || isSameDay(start, day)) return null;
    final last = dayFromNumber(dayNumber(start) + extraDays);
    return '${localizations.formatShortMonthDay(start)} – '
        '${localizations.formatShortMonthDay(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final time = _dates(localizations) ??
        localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.date));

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
