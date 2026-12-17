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
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final bool Function(DateTime day) isDayEnabled;
  final ValueChanged<DateTime> onDayTap;
  final bool highlightWeekends;

  static const double rowHeight = 52;

  /// The height of the grid for [month], which has 4, 5 or 6 weeks.
  static double heightOf(DateTime month) =>
      monthGridDays(month).length ~/ 7 * rowHeight;

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month);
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

/// The narrow weekday names above the grid, Monday first.
class WeekdayLabels extends StatelessWidget {
  const WeekdayLabels({super.key, required this.highlightWeekends});

  final bool highlightWeekends;

  @override
  Widget build(BuildContext context) {
    // narrowWeekdays starts on Sunday; the grid starts on Monday.
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final style = Theme.of(context).textTheme.labelMedium;
    final weekendStyle = style?.copyWith(
      color: Theme.of(context).colorScheme.error,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (var i = 1; i <= 7; i++)
            Expanded(
              child: Text(
                names[i % 7],
                textAlign: TextAlign.center,
                style: highlightWeekends && i >= 6 ? weekendStyle : style,
              ),
            ),
        ],
      ),
    );
  }
}
