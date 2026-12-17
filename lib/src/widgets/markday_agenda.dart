import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';
import 'markday_day_events.dart';

/// A scrolling list of upcoming events, grouped under a heading for each day.
///
/// Scrolls by itself using a [ListView], so give it a bounded height (such as
/// inside an [Expanded] or [SizedBox]) when placing it inside a [Column] or
/// another scrolling list.
///
/// Recurring events are expanded from [startDate] (today by default) through
/// [endDate] (90 days from [startDate] by default).
class MarkdayAgenda extends StatelessWidget {
  const MarkdayAgenda({
    super.key,
    required this.events,
    this.startDate,
    this.endDate,
    this.eventBuilder,
    this.emptyState = const Text('No upcoming events.'),
    this.padding,
    this.allDayLabel = 'All day',
  });

  final List<MarkdayEvent> events;

  /// First day to include. Defaults to today.
  final DateTime? startDate;

  /// Last day to include. Defaults to all future single events and 90 days
  /// of recurring events from [startDate].
  final DateTime? endDate;

  /// Replaces the default row for each event; [day] is the date of that
  /// occurrence.
  final Widget Function(BuildContext context, MarkdayEvent event, DateTime day)?
      eventBuilder;

  /// Shown when there are no upcoming events from [startDate] onward.
  final Widget emptyState;

  /// Padding around the scrolling list.
  final EdgeInsetsGeometry? padding;

  /// Shown instead of a time on all-day events.
  final String allDayLabel;

  @override
  Widget build(BuildContext context) {
    final start = dateOnly(startDate ?? DateTime.now());
    final end = endDate != null ? dateOnly(endDate!) : null;
    final grouped = _groupUpcomingEvents(events, start, end);

    if (grouped.isEmpty) {
      return Center(child: emptyState);
    }

    final days = grouped.keys.toList()..sort();

    return ListView.separated(
      padding: padding,
      itemCount: days.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final day = days[index];
        return MarkdayDayEvents(
          day: day,
          events: grouped[day]!,
          allDayLabel: allDayLabel,
          eventBuilder: eventBuilder == null
              ? null
              : (context, event) => eventBuilder!(context, event, day),
        );
      },
    );
  }
}

Map<DateTime, List<MarkdayEvent>> _groupUpcomingEvents(
  List<MarkdayEvent> events,
  DateTime start,
  DateTime? end,
) {
  if (end != null && end.isBefore(start)) return const {};

  final recurringEnd = end ?? DateTime(start.year, start.month, start.day + 90);
  final grouped = <DateTime, List<MarkdayEvent>>{};

  for (final event in events) {
    if (event.recurrence == null) {
      final day = dateOnly(event.date);
      if (!day.isBefore(start) && (end == null || !day.isAfter(end))) {
        grouped.putIfAbsent(day, () => []).add(event);
      }
      continue;
    }

    for (final occurrence in occurrencesBetween(event, start, recurringEnd)) {
      grouped.putIfAbsent(dateOnly(occurrence), () => []).add(event);
    }
  }
  return grouped;
}
