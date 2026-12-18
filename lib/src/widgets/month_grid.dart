import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import 'day_cell.dart';

/// The weeks of one month, without the weekday labels, so that months can
/// slide under labels that stay put.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.eventsOn,
    required this.isDayEnabled,
    required this.onDayTap,
    required this.highlightWeekends,
    required this.firstDayOfWeek,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final bool Function(DateTime day) isDayEnabled;
  final ValueChanged<DateTime> onDayTap;
  final bool highlightWeekends;
  final int firstDayOfWeek;

  static const double rowHeight = 52;

  /// The height of the grid for [month], which has 4, 5 or 6 weeks
  /// depending on [firstDayOfWeek].
  static double heightOf(DateTime month, int firstDayOfWeek) =>
      monthGridDays(month, firstDayOfWeek: firstDayOfWeek).length ~/
      7 *
      rowHeight;

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month, firstDayOfWeek: firstDayOfWeek);
    final weeks = [
      for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
                      isSelected: isSameDay(day, selectedDay),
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

/// The narrow weekday names above the grid, starting on [firstDayOfWeek].
class WeekdayLabels extends StatelessWidget {
  const WeekdayLabels({
    super.key,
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
