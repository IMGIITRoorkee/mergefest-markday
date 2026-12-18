import '../date_utils.dart';
import '../event_layout.dart';
import '../event_loading.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import 'month_grid.dart';
import 'month_header.dart';
import 'month_year_picker.dart';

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
    this.eventLoader,
    this.loadErrorBuilder,
    this.firstDayOfWeek = DateTime.monday,
    this.dimPastDays = false,
  }) : assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  /// Events the app already has. Shown with the events from [eventLoader] if
  /// there is one; an event in both shows once.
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

  /// Loads the events of each month as the user moves to it, for apps that
  /// get their events from a server.
  ///
  /// It is called with the first and last day of the grid. A thin bar under
  /// the header shows while it loads, and the calendar can still be used. A
  /// month that has loaded is remembered for as long as the calendar is shown,
  /// so going back to it shows its events straight away. Call
  /// [MarkdayController.reloadEvents] to load them again.
  ///
  /// Read the loaded events from [MarkdayController.loadedEvents] to show them
  /// in a list of your own.
  final MarkdayEventLoader? eventLoader;

  /// Shown under the header when [eventLoader] fails for the month on screen,
  /// in place of the default message and retry button. Call `retry` to load
  /// the month again.
  final Widget Function(BuildContext context, Object error, VoidCallback retry)?
      loadErrorBuilder;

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
    _effectiveController.setEventLoader(
      widget.eventLoader,
      firstDayOfWeek: widget.firstDayOfWeek,
    );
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
      oldController.setEventLoader(null);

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
    widget.controller?.setEventLoader(null);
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

  Future<void> _showMonthPicker() async {
    final selectedMonth = await showDialog<DateTime>(
      context: context,
      builder: (context) => MonthYearPicker(
        initialMonth: _effectiveController.month,
        isMonthEnabled: _effectiveController.canShowMonth,
      ),
    );

    if (selectedMonth != null && mounted) {
      _effectiveController.showMonth(selectedMonth);
    }
  /// A bar while the month loads, or a message if it failed. Space for the
  /// bar is kept when nothing loads, so the grid doesn't jump.
  Widget _buildLoadState(BuildContext context, MarkdayController controller) {
    final error = controller.eventsError;
    if (error != null) {
      return widget.loadErrorBuilder
              ?.call(context, error, controller.retryEvents) ??
          _LoadError(onRetry: controller.retryEvents);
    }
    return SizedBox(
      height: 4,
      child: controller.isLoadingEvents
          ? const LinearProgressIndicator(semanticsLabel: 'Loading events')
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _effectiveController;
    final days = monthGridDays(
      controller.month,
      firstDayOfWeek: widget.firstDayOfWeek,
    );
    final shown = widget.eventLoader == null
        ? widget.events
        : withoutRepeats([...widget.events, ...controller.loadedEvents]);
    final gridEvents = buildGridEvents(shown, days);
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
          onMonthTap: _showMonthPicker,
        ),
        if (widget.eventLoader != null) _buildLoadState(context, controller),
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
            child: Icon(Icons.error_outline, color: colors.error, size: 20),
          ),
          Expanded(
            child: Text(
              "Couldn't load this month's events",
              style: TextStyle(color: colors.error),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
