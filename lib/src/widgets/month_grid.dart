import '../date_utils.dart';
import '../event_layout.dart';
import '../markday_event.dart';
import '../material.dart';
import 'day_cell.dart';
import 'week_bars.dart';

/// The weeks of one month, without the weekday labels, so that months can
/// slide under labels that stay put.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.days,
    required this.today,
    required this.selectedDay,
    this.focusedDay,
    this.rangeStart,
    this.rangeEnd,
    required this.eventsOn,
    required this.eventCountOn,
    required this.eventCountLabel,
    required this.isDayEnabled,
    required this.onDayTap,
    required this.highlightWeekends,
    this.weekLayouts = const [],
    required this.firstDayOfWeek,
    this.dimPastDays = false,
  });

  final DateTime month;
  final List<DateTime> days;
  final DateTime today;
  final DateTime? selectedDay;
  final DateTime? focusedDay;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;
  final List<MarkdayEvent> Function(DateTime day) eventsOn;
  final int Function(DateTime day) eventCountOn;
  final String Function(int count) eventCountLabel;
  final bool Function(DateTime day) isDayEnabled;
  final ValueChanged<DateTime> onDayTap;
  final bool highlightWeekends;
  final List<WeekBarLayout> weekLayouts;
  final int firstDayOfWeek;
  final bool dimPastDays;

  static const double rowHeight = 52;

  /// The height of a grid with [weekCount] weeks, whose rows are taller by
  /// the space for the event bars in [weekLayouts].
  static double heightOf(int weekCount, List<WeekBarLayout> weekLayouts) {
    var height = 0.0;
    for (var i = 0; i < weekCount; i++) {
      final layout =
          i < weekLayouts.length ? weekLayouts[i] : WeekBarLayout.empty;
      height += rowHeight + weekBarsAreaHeight(layout);
    }
    return height;
  }

  bool _isInsideRange(DateTime day) {
    final start = rangeStart;
    final end = rangeEnd;
    if (start == null || end == null) return false;
    return day.isAfter(start) && day.isBefore(end);
  }

  bool get _hasFullRange =>
      rangeStart != null &&
      rangeEnd != null &&
      !isSameDay(rangeStart, rangeEnd);

  @override
  Widget build(BuildContext context) {
    final weeks = [
      for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var weekIndex = 0; weekIndex < weeks.length; weekIndex++)
          _buildWeekRow(
            weeks[weekIndex],
            weekIndex < weekLayouts.length
                ? weekLayouts[weekIndex]
                : WeekBarLayout.empty,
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
                    eventCount: eventCountOn(day),
                    eventCountLabel: eventCountLabel,
                    isOutsideMonth: day.month != month.month,
                    isToday: isSameDay(day, today),
                    isEnabled: isDayEnabled(day),
                    isPast: dimPastDays && day.isBefore(dateOnly(today)),
                    isSelected: isSameDay(day, selectedDay) ||
                        isSameDay(day, rangeStart) ||
                        isSameDay(day, rangeEnd),
                    isFocused: isSameDay(day, focusedDay),
                    joinsPrevious: _hasFullRange &&
                        (_isInsideRange(day) || isSameDay(day, rangeEnd)),
                    joinsNext: _hasFullRange &&
                        (_isInsideRange(day) || isSameDay(day, rangeStart)),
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
              // The day labels count these events, so reading the bars too
              // would repeat them with no date.
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: WeekBarsOverlay(
                    layout: layout,
                    week: week,
                    today: dateOnly(today),
                    dimPastDays: dimPastDays,
                  ),
                ),
              ),
            ),
        ],
      ),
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
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final style = Theme.of(context).textTheme.labelMedium;
    final weekendStyle = style?.copyWith(
      color: Theme.of(context).colorScheme.error,
    );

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
