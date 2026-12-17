import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';

/// The list of one day's events: all-day ones first, then by time of day.
class MarkdayDayEvents extends StatelessWidget {
  const MarkdayDayEvents({
    super.key,
    required this.day,
    required this.events,
    this.eventBuilder,
    this.emptyState = const Text('Nothing on this day.'),
    this.allDayLabel = 'All day',
  });

  final DateTime day;

  /// The events on [day]; they are not filtered by date.
  final List<MarkdayEvent> events;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

  /// Shown when [events] is empty.
  final Widget emptyState;

  /// Shown instead of a time on all-day events. Pass a translated string to
  /// show it in the app's language.
  final String allDayLabel;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    // Not by the full date, as a recurring event keeps the date it started on.
    final sorted = [
      ...events.where((event) => event.isAllDay),
      ...events.where((event) => !event.isAllDay).toList()
        ..sort((a, b) => compareTimeOfDay(a.date, b.date)),
    ];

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
              _EventTile(event: event, allDayLabel: allDayLabel),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.allDayLabel});

  final MarkdayEvent event;
  final String allDayLabel;

  @override
  Widget build(BuildContext context) {
    final time = event.isAllDay
        ? allDayLabel
        : MaterialLocalizations.of(context)
            .formatTimeOfDay(TimeOfDay.fromDateTime(event.date));

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 6,
        backgroundColor: event.color ?? Theme.of(context).colorScheme.primary,
      ),
      title: Text(event.title),
      subtitle: Text(
        [time, if (event.description != null) event.description!].join(' · '),
      ),
    );
  }
}
