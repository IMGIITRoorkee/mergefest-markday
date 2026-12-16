import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';
import 'month_grid.dart';
import 'month_header.dart';

/// A month calendar that puts a dot under each day that has events.
class MarkdayCalendar extends StatefulWidget {
  const MarkdayCalendar({
    super.key,
    this.events = const [],
    this.initialMonth,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month.
  final DateTime? initialMonth;

  /// Called with the tapped day and its events, as the objects in [events].
  ///
  /// A recurring event keeps the date its series started on, so use the day
  /// for the date of the occurrence.
  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  /// Decides whether [day] can be selected. Disabled days look faded, ignore
  /// taps and never call [onDaySelected], but still show their event dots.
  /// If the selected day becomes disabled, the selection is cleared and does
  /// not come back when the day is enabled again.
  final bool Function(DateTime day)? isDayEnabled;

  /// Colours Saturday and Sunday, their numbers and their weekday labels,
  /// with the theme's error colour. Selected days and days outside the
  /// month keep their usual look.
  final bool highlightWeekends;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  late DateTime _month = firstOfMonth(widget.initialMonth ?? DateTime.now());
  DateTime? _selectedDay;

  void _showMonth(int offset) {
    setState(() => _month = addMonths(_month, offset));
  }

  bool _isEnabled(DateTime day) => widget.isDayEnabled?.call(day) ?? true;

  @override
  void didUpdateWidget(MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Forget a selection that can no longer be made, for good. No setState
    // needed: this runs just before build.
    final selected = _selectedDay;
    if (selected != null && !_isEnabled(selected)) _selectedDay = null;
  }

  void _selectDay(DateTime day, List<MarkdayEvent> events) {
    if (!_isEnabled(day)) return;
    setState(() => _selectedDay = day);
    widget.onDaySelected?.call(day, events);
  }

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(_month);
    final eventsByDay = <DateTime, List<MarkdayEvent>>{};
    for (final event in widget.events) {
      for (final date in occurrencesBetween(event, days.first, days.last)) {
        eventsByDay.putIfAbsent(dateOnly(date), () => []).add(event);
      }
    }
    List<MarkdayEvent> eventsOn(DateTime day) =>
        eventsByDay[dateOnly(day)] ?? const [];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MonthHeader(
          month: _month,
          onPrevious: () => _showMonth(-1),
          onNext: () => _showMonth(1),
        ),
        MonthGrid(
          month: _month,
          today: DateTime.now(),
          selectedDay: _selectedDay,
          eventsOn: eventsOn,
          isDayEnabled: _isEnabled,
          onDayTap: (day) => _selectDay(day, eventsOn(day)),
          highlightWeekends: widget.highlightWeekends,
        ),
      ],
    );
  }
}
