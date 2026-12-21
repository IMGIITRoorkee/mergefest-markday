import '../color_contrast.dart';
import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';

/// The list of one day's events, by time of day.
class MarkdayDayEvents extends StatelessWidget {
  const MarkdayDayEvents({
    super.key,
    required this.day,
    required this.events,
    this.eventBuilder,
    this.emptyState = const Text('Nothing on this day.'),
  });

  final DateTime day;

  /// The events on [day]; they are not filtered by date.
  final List<MarkdayEvent> events;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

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
              _EventTile(event: event, day: day),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.day});

  final MarkdayEvent event;
  final DateTime day;

  /// The event's dates, like "Dec 21 – Dec 23", if it started before [day]
  /// and is still on; otherwise null.
  String? _dates(MaterialLocalizations localizations) {
    if (event.recurrence != null || event.end == null) return null;
    if (!dateOnly(event.date).isBefore(dateOnly(day))) return null;
    final last = dayFromNumber(lastCoveredDayNumber(event.date, event.end));
    final lastDay = DateTime(last.year, last.month, last.day);
    if (lastDay.isBefore(dateOnly(day))) return null;
    return '${localizations.formatShortMonthDay(event.date)} – '
        '${localizations.formatShortMonthDay(lastDay)}';
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final time = _dates(localizations) ??
        localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.date));

    return ListTile(
      contentPadding: EdgeInsets.zero,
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
