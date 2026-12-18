import '../date_utils.dart';
import '../event_layout.dart';
import '../markday_event.dart';
import '../material.dart';
import 'day_cell.dart';
import 'event_markers.dart';
import 'week_bars.dart';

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
    this.markerStyle = MarkdayMarkerStyle.dots,
    this.weekLayouts = const [],
    required this.firstDayOfWeek,
    this.dimPastDays = false,
  });

  final DateTime month;
  final DateTime today;
  final DateTime? selectedDay;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final bool Function(DateTime day) isDayEnabled;
  final ValueChanged<DateTime> onDayTap;
  final bool highlightWeekends;
  final MarkdayMarkerStyle markerStyle;
  final List<WeekBarLayout> weekLayouts;
  final int firstDayOfWeek;
  final bool dimPastDays;

  static const double rowHeight = 52;

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month, firstDayOfWeek: firstDayOfWeek);
    final weeks = [
      for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WeekdayLabels(highlightWeekends: highlightWeekends),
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
                      markerStyle: markerStyle,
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

  Widget _buildWeekRow(List<DateTime> week, WeekBarLayout layout) {
    final barsHeight = weekBarsAreaHeight(layout);

    return SizedBox(
      height: rowHeight + barsHeight,
      child: Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    isWeekend: highlightWeekends &&
                        (day.weekday == DateTime.saturday ||
                            day.weekday == DateTime.sunday),
                    barsAreaHeight: barsHeight,
                  ),
                ),
            ],
          ),
          if (barsHeight > 0)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: DayCell.barsTop,
              height: barsHeight,
              child: IgnorePointer(
                child: WeekBarsOverlay(layout: layout),
              ),
            ),
        ],
      ),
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
