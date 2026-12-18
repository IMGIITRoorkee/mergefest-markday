import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import 'day_cell.dart';

class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDay,
    this.rangeStart,
    this.rangeEnd,
    required this.eventsOn,
    required this.isDayEnabled,
    required this.onDayTap,
    required this.highlightWeekends,
    required this.firstDayOfWeek,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final bool Function(DateTime day) isDayEnabled;
  final ValueChanged<DateTime> onDayTap;
  final bool highlightWeekends;
  final int firstDayOfWeek;

  static const double rowHeight = 52;

  /// Whether [day] is strictly between [rangeStart] and [rangeEnd].
  bool _isInsideRange(DateTime day) {
    final start = rangeStart;
    final end = rangeEnd;
    if (start == null || end == null) return false;
    return day.isAfter(start) && day.isBefore(end);
  }

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month, firstDayOfWeek: firstDayOfWeek);
    final hasFullRange = rangeStart != null &&
        rangeEnd != null &&
        !isSameDay(rangeStart, rangeEnd);
    final weeks = [
      for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WeekdayLabels(
          highlightWeekends: highlightWeekends,
          firstDayOfWeek: firstDayOfWeek,
        ),
        for (final week in weeks)
          SizedBox(
            height: rowHeight,
            child: Row(
              children: [
                for (final day in week)
                  Expanded(
                    child: DayCell(
                      day: day,
                      events: eventsOn(day),
                      isOutsideMonth: day.month != month.month,
                      isToday: isSameDay(day, today),
                      isEnabled: isDayEnabled(day),
                      isSelected: isSameDay(day, selectedDay) ||
                          isSameDay(day, rangeStart) ||
                          isSameDay(day, rangeEnd),
                      joinsPrevious: hasFullRange &&
                          (_isInsideRange(day) || isSameDay(day, rangeEnd)),
                      joinsNext: hasFullRange &&
                          (_isInsideRange(day) || isSameDay(day, rangeStart)),
                      onTap: () => onDayTap(day),
                      isWeekend: highlightWeekends &&
                          (day.weekday == DateTime.saturday ||
                              day.weekday == DateTime.sunday),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels({
    required this.highlightWeekends,
    required this.firstDayOfWeek,
  });

  final bool highlightWeekends;
  final int firstDayOfWeek;

  @override
  Widget build(BuildContext context) {
    // narrowWeekdays starts on Sunday, so the label for a weekday number
    // (Monday is 1, Sunday is 7) is at weekday % 7.
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final style = Theme.of(context).textTheme.labelMedium;
    final weekendStyle = style?.copyWith(
      color: Theme.of(context).colorScheme.error,
    );

    // The weekday of each column, left to right. Weeks that start on Sunday
    // give 7, 1, 2, 3, 4, 5, 6.
    final weekdays = [
      for (var i = 0; i < 7; i++) (firstDayOfWeek - 1 + i) % 7 + 1,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final weekday in weekdays)
            Expanded(
              child: Text(
                names[weekday % 7],
                textAlign: TextAlign.center,
                style: highlightWeekends &&
                        (weekday == DateTime.saturday ||
                            weekday == DateTime.sunday)
                    ? weekendStyle
                    : style,
              ),
            ),
        ],
      ),
    );
  }
}
