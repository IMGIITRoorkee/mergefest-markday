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
  Widget build(BuildContext context) => DayOccurrenceList(
        day: day,
        occurrences: [
          for (final event in events)
            MarkdayOccurrence(event, event.date, event.date),
        ],
        emptyState: emptyState,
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
    this.emptyState = const SizedBox.shrink(),
  });

  final DateTime day;
  final List<MarkdayOccurrence> occurrences;
  final Widget Function(BuildContext, MarkdayOccurrence)? itemBuilder;
  final Widget emptyState;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final sorted = [...occurrences]
      ..sort((a, b) => compareTimeOfDay(a.start, b.start));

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
          itemBuilder?.call(context, item) ?? _EventTile(item: item),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.item});

  final MarkdayOccurrence item;

  @override
  Widget build(BuildContext context) {
    final event = item.event;
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(item.start));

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
