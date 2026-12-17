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
    required this.eventsOn,
    required this.isDayEnabled,
    this.dimPastDays = false,
    required this.onDayTap,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final bool Function(DateTime day) isDayEnabled;
  final bool dimPastDays;
  final ValueChanged<DateTime> onDayTap;

  static const double rowHeight = 52;

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month);
    final weeks = [
      for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WeekdayLabels(),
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
                      isPast: dimPastDays && day.isBefore(dateOnly(today)),
                      isSelected: isSameDay(day, selectedDay),
                      onTap: () => onDayTap(day),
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
  @override
  Widget build(BuildContext context) {
    // narrowWeekdays starts on Sunday; the grid starts on Monday.
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final style = Theme.of(context).textTheme.labelMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (var i = 1; i <= 7; i++)
            Expanded(
              child: Text(
                names[i % 7],
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}
