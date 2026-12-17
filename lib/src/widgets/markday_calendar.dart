import '../date_utils.dart';
import '../markday_controller.dart';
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
    this.firstMonth,
    this.lastMonth,
    this.controller,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  /// If it is outside [firstMonth] and [lastMonth], the nearest month inside
  /// them is shown instead.
  final DateTime? initialMonth;

  /// The earliest month the user can move to. Only its month and year count.
  /// There is no limit when it is null. A [controller] that shows an earlier
  /// month is moved to this one.
  final DateTime? firstMonth;

  /// The latest month the user can move to. Only its month and year count.
  /// There is no limit when it is null. A [controller] that shows a later
  /// month is moved to this one.
  final DateTime? lastMonth;

  /// Optional controller to read or update the visible month and selected day.
  final MarkdayController? controller;

  /// Called with the tapped day and its events, as the objects in [events].
  ///
  /// A recurring event keeps the date its series started on, so use the day
  /// for the date of the occurrence.
  ///
  /// Not called when code changes the selection through [MarkdayController]
  /// (such as [MarkdayController.selectDay] or [MarkdayController.clearSelection]),
  /// so programmatic updates do not trigger user tap callbacks or feedback loops.
  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  /// Decides whether [day] can be selected. Disabled days look faded, ignore
  /// taps and never call [onDaySelected], but still show their event dots.
  /// If the selected day becomes disabled, the selection is cleared and does
  /// not come back when the day is enabled again.
  final bool Function(DateTime day)? isDayEnabled;

  /// Whether Saturdays and Sundays are coloured differently. On by default.
  final bool highlightWeekends;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  MarkdayController? _internalController;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  bool _isEnabled(DateTime day) => widget.isDayEnabled?.call(day) ?? true;

  /// [month] moved to the nearest month inside [firstMonth] and [lastMonth].
  DateTime _clamp(DateTime month) {
    final first = widget.firstMonth;
    final last = widget.lastMonth;
    if (first != null && month.isBefore(firstOfMonth(first))) {
      return firstOfMonth(first);
    }
    if (last != null && month.isAfter(firstOfMonth(last))) {
      return firstOfMonth(last);
    }
    return month;
  }

  bool _canShow(int offset) {
    final month = addMonths(_effectiveController.month, offset);
    return isSameDay(month, _clamp(month));
  }

  /// Moves the controller back inside the limits, or both arrows would stay
  /// disabled. Waits for the next frame for a controller the parent owns.
  void _scheduleClampMonth() {
    if (_effectiveController.month == _clamp(_effectiveController.month)) {
      return;
    }
    if (widget.controller == null) {
      _effectiveController.showMonth(_clamp(_effectiveController.month));
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _effectiveController.showMonth(_clamp(_effectiveController.month));
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = MarkdayController(
        initialMonth: _clamp(
          firstOfMonth(widget.initialMonth ?? DateTime.now()),
        ),
      );
    }
    _effectiveController.addListener(_handleControllerChanged);
    _scheduleClampMonth();
    _scheduleClearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);

      if (widget.controller == null) {
        _internalController ??= MarkdayController(
          initialMonth: oldController.month,
          initialSelectedDay: oldController.selectedDay,
        );
      } else {
        _internalController?.dispose();
        _internalController = null;
      }

      _effectiveController.addListener(_handleControllerChanged);
    }

    _scheduleClampMonth();
    _scheduleClearDisabledSelection();
  }

  void _scheduleClearDisabledSelection() {
    final selected = _effectiveController.selectedDay;
    if (selected == null || _isEnabled(selected)) return;
    if (widget.controller == null) {
      _effectiveController.clearSelection();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = _effectiveController.selectedDay;
      if (current != null && !_isEnabled(current)) {
        _effectiveController.clearSelection();
      }
    });
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _internalController?.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {});
    _scheduleClampMonth();
    _scheduleClearDisabledSelection();
  }

  void _handleDayTap(DateTime day, List<MarkdayEvent> events) {
    if (!_isEnabled(day)) return;
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, events);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _effectiveController;
    final days = monthGridDays(controller.month);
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
          month: controller.month,
          onPrevious: _canShow(-1) ? controller.previousMonth : null,
          onNext: _canShow(1) ? controller.nextMonth : null,
        ),
        MonthGrid(
          month: controller.month,
          today: DateTime.now(),
          selectedDay: controller.selectedDay,
          eventsOn: eventsOn,
          isDayEnabled: _isEnabled,
          onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
          highlightWeekends: widget.highlightWeekends,
        ),
      ],
    );
  }
}
