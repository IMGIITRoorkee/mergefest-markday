import '../date_utils.dart';
import '../event_layout.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import 'month_grid.dart';
import 'month_header.dart';

/// How taps select days in a [MarkdayCalendar].
enum MarkdaySelectionMode {
  /// A tap selects one day. This is the default.
  single,

  /// Two taps select a range of days. See [MarkdayCalendar.selectionMode].
  range,
}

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
    this.selectionMode = MarkdaySelectionMode.single,
    this.onRangeSelected,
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

  /// Whether a tap selects one day or builds a range of days.
  ///
  /// In [MarkdaySelectionMode.range]:
  /// - The first tap sets the start of a new range and calls
  ///   [onRangeSelected] with a null end.
  /// - The second tap sets the end. If it is before the start, the two swap,
  ///   so the start is always the earlier day. Tapping the start again makes
  ///   a one-day range, where start and end are the same day.
  /// - A third tap starts a new range, like the first.
  /// - Disabled days (see [isDayEnabled]) can't be tapped, so they are never
  ///   the start or the end. A disabled day between them stays in the range:
  ///   it looks faded inside the band and [onRangeSelected] still reports the
  ///   whole range, so skip such days yourself if you need to. If the start
  ///   or the end becomes disabled, the range is cleared.
  /// - The range is kept in the [controller], so it stays while the user moves
  ///   to other months. A faded day from the month before or after can be
  ///   tapped too, and doing so does not change the month.
  /// - [onDaySelected] is not called.
  final MarkdaySelectionMode selectionMode;

  /// Called in [MarkdaySelectionMode.range] after each tap, with the first
  /// and last day of the range. [end] is null while only the start has been
  /// picked.
  ///
  /// Not called when code changes the range through
  /// [MarkdayController.selectRange] or [MarkdayController.clearSelection].
  final void Function(DateTime start, DateTime? end)? onRangeSelected;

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
      _internalController =
          MarkdayController(initialMonth: widget.initialMonth);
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
        final start = oldController.rangeStart;
        if (start != null) {
          _internalController!.selectRange(start, oldController.rangeEnd);
        }
      } else {
        _internalController?.dispose();
        _internalController = null;
      }

      _effectiveController.addListener(_handleControllerChanged);
    }

    _applyMonthLimits();
    _scheduleClearDisabledSelection();
  }

  /// Whether the selected day, or the start or end of the selected range,
  /// is disabled.
  bool _hasDisabledSelection() {
    final controller = _effectiveController;
    for (final day in [
      controller.selectedDay,
      controller.rangeStart,
      controller.rangeEnd,
    ]) {
      if (day != null && !_isEnabled(day)) return true;
    }
    return false;
  }

  void _scheduleClearDisabledSelection() {
    if (!_hasDisabledSelection()) return;
    if (widget.controller == null) {
      _effectiveController.clearSelection();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_hasDisabledSelection()) _effectiveController.clearSelection();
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
    if (widget.selectionMode == MarkdaySelectionMode.range) {
      _handleRangeTap(day);
      return;
    }
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, events);
  }

  void _handleRangeTap(DateTime day) {
    final controller = _effectiveController;
    final start = controller.rangeStart;
    if (start != null && controller.rangeEnd == null) {
      controller.selectRange(start, day);
    } else {
      controller.selectRange(day);
    }
    widget.onRangeSelected?.call(controller.rangeStart!, controller.rangeEnd);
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
          rangeStart: controller.rangeStart,
          rangeEnd: controller.rangeEnd,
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
