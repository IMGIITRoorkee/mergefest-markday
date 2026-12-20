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
              _EventTile(event: event, onUrlTap: onUrlTap),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, this.onUrlTap});

  final MarkdayEvent event;
  final void Function(Uri url)? onUrlTap;

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(event.date));

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: event.url != null && onUrlTap != null
          ? () => onUrlTap!(event.url!)
          : null,
      trailing: event.url == null
          ? null
          : const Tooltip(
              message: 'Event link',
              child: Icon(Icons.link),
            ),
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
