import '../date_utils.dart';
import '../event_layout.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import 'month_grid.dart';
import 'month_header.dart';

/// A month calendar that puts a dot under each day that has events.
class MarkdayCalendar extends StatefulWidget {
  const MarkdayCalendar({
    super.key,
    this.events = const [],
    this.initialMonth,
    this.initialSelectedDay,
    this.firstMonth,
    this.lastMonth,
    this.controller,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
    this.firstDayOfWeek = DateTime.monday,
    this.dimPastDays = false,
  }) : assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  /// If it is outside [firstMonth] and [lastMonth], the nearest month inside
  /// them is shown instead.
  final DateTime? initialMonth;

  /// The day that starts out selected. Only its date counts, not its time.
  ///
  /// When [initialMonth] is null the calendar opens on this day's month. If
  /// both are set, [initialMonth] decides the month shown, and the selection
  /// appears when the user moves to the month of this day.
  ///
  /// It is selected on the first frame and [onDaySelected] is not called for
  /// it. A day that [isDayEnabled] rejects, or that is outside [firstMonth]
  /// and [lastMonth], is not selected. Only the first value counts: changing
  /// it later does nothing. Ignored when [controller] is provided; give the
  /// controller an `initialSelectedDay` instead.
  final DateTime? initialSelectedDay;

  /// The earliest month the user can move to. Only its month and year count.
  /// There is no limit when it is null. A [controller] that shows an earlier
  /// month is moved to this one. Days of earlier months that the grid shows
  /// look disabled and can't be selected.
  final DateTime? firstMonth;

  /// The latest month the user can move to. Only its month and year count.
  /// There is no limit when it is null. A [controller] that shows a later
  /// month is moved to this one. Days of later months that the grid shows look
  /// disabled and can't be selected.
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

  /// Colours Saturday and Sunday, their numbers and their weekday labels,
  /// with the theme's error colour. Selected days and days outside the
  /// month keep their usual look.
  final bool highlightWeekends;

  /// The day each week starts on, from [DateTime.monday] to
  /// [DateTime.sunday]. Defaults to Monday.
  final int firstDayOfWeek;

  /// Fades the number and event dots of days before today. Off by default.
  ///
  /// Past days can still be tapped, and today and later days look the same.
  final bool dimPastDays;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  MarkdayController? _internalController;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  /// A day from a month outside [firstMonth] and [lastMonth] (the grid shows a
  /// few) counts as disabled, so it can't be selected or reported.
  bool _isEnabled(DateTime day) =>
      _effectiveController.canShowMonth(day) &&
      (widget.isDayEnabled?.call(day) ?? true);

  bool _canShow(int offset) => _effectiveController
      .canShowMonth(addMonths(_effectiveController.month, offset));

  /// Hands the limits to the controller, which keeps itself inside them.
  void _applyMonthLimits() {
    _effectiveController.setMonthLimits(widget.firstMonth, widget.lastMonth);
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = MarkdayController(
        initialMonth: widget.initialMonth,
        initialSelectedDay: widget.initialSelectedDay,
      );
    }
    _applyMonthLimits();
    _effectiveController.addListener(_handleControllerChanged);
    _scheduleClearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);
      oldController.setMonthLimits(null, null);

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

    _applyMonthLimits();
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
    // A controller the parent owns outlives the calendar.
    widget.controller?.setMonthLimits(null, null);
    _internalController?.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {});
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
    final days = monthGridDays(
      controller.month,
      firstDayOfWeek: widget.firstDayOfWeek,
    );
    final gridEvents = buildGridEvents(widget.events, days);
    List<MarkdayEvent> eventsOn(DateTime day) =>
        gridEvents.allEventsByDay[dateOnly(day)] ?? const [];
    List<MarkdayEvent> singleDayEventsOn(DateTime day) =>
        gridEvents.singleDayEventsByDay[dateOnly(day)] ?? const [];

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
          eventsOn: singleDayEventsOn,
          isDayEnabled: _isEnabled,
          onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
          highlightWeekends: widget.highlightWeekends,
          weekLayouts: gridEvents.weekLayouts,
          firstDayOfWeek: widget.firstDayOfWeek,
          dimPastDays: widget.dimPastDays,
        ),
      ],
    );
  }
}
