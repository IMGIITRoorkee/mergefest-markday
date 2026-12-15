import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import 'markday_day_events.dart';

/// A scrolling list of upcoming events, grouped under a heading for each day.
class MarkdayAgenda extends StatelessWidget {
  const MarkdayAgenda({
    super.key,
    required this.events,
    this.startDate,
    this.eventBuilder,
    this.emptyState = const Text('No upcoming events.'),
    this.padding,
  });

  final List<MarkdayEvent> events;

  /// First day to include. Defaults to today.
  final DateTime? startDate;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

  /// Shown when there are no upcoming events from [startDate] onward.
  final Widget emptyState;

  /// Padding around the scrolling list.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final start = dateOnly(startDate ?? DateTime.now());
    final grouped = _groupUpcomingEvents(events, start);

    if (grouped.isEmpty) {
      return Center(child: emptyState);
    }

    final days = grouped.keys.toList();

    return ListView.separated(
      padding: padding,
      itemCount: days.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final day = days[index];
        return MarkdayDayEvents(
          day: day,
          events: grouped[day]!,
          eventBuilder: eventBuilder,
        );
      },
    );
  }
}

Map<DateTime, List<MarkdayEvent>> _groupUpcomingEvents(
  List<MarkdayEvent> events,
  DateTime start,
) {
  final upcoming = events.indexed
      .where((entry) => !dateOnly(entry.$2.date).isBefore(start))
      .toList()
    ..sort((a, b) {
      final byDate = a.$2.date.compareTo(b.$2.date);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });

  final grouped = <DateTime, List<MarkdayEvent>>{};
  for (final entry in upcoming) {
    final day = dateOnly(entry.$2.date);
    grouped.putIfAbsent(day, () => []).add(entry.$2);
  }
  return grouped;
}
