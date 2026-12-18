import 'package:flutter/services.dart';

import '../date_utils.dart';
import '../event_layout.dart';
import '../event_loading.dart';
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
  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'MarkdayCalendarGrid');
  DateTime? _focusedDay;
  bool _hasGridFocus = false;
  bool _showFocusRing = false;

  bool _isInVisibleMonth(DateTime day) {
    final month = _effectiveController.month;
    return day.year == month.year && day.month == month.month;
  }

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
    _gridFocusNode.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {
      if (_hasGridFocus && _showFocusRing && _focusedDay != null) {
        _focusedDay = _clampToMonth(_focusedDay!, _effectiveController.month);
      }
    });
    _scheduleClearDisabledSelection();
  }

  DateTime _initialFocusDay() {
    final month = _effectiveController.month;
    final selected = _effectiveController.selectedDay;
    final today = dateOnly(DateTime.now());
    if (selected != null &&
        selected.year == month.year &&
        selected.month == month.month) {
      return selected;
    }
    if (today.year == month.year && today.month == month.month) {
      return today;
    }
    return month;
  }

  DateTime _clampToMonth(DateTime day, DateTime targetMonth) {
    final lastDayOfTarget =
        DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final clampedDay = day.day > lastDayOfTarget ? lastDayOfTarget : day.day;
    return DateTime(targetMonth.year, targetMonth.month, clampedDay);
  }

  void _moveFocusTo(DateTime target, DateTime current) {
    final normalized = dateOnly(target);
    final targetMonth = firstOfMonth(normalized);
    if (!_effectiveController.canShowMonth(targetMonth)) {
      setState(() {
        _focusedDay = current;
        _showFocusRing = true;
      });
      return;
    }
    _focusedDay = normalized;
    _showFocusRing = true;
    if (_effectiveController.month != targetMonth) {
      _effectiveController.showMonth(targetMonth);
    } else {
      setState(() {});
    }
  }

  void _handleDayTap(
    DateTime day,
    List<MarkdayEvent> events, {
    bool fromKeyboard = false,
  }) {
    if (!_isEnabled(day)) return;
    if (fromKeyboard) {
      _gridFocusNode.requestFocus();
      _focusedDay = dateOnly(day);
      _showFocusRing = true;
    } else {
      setState(() {
        _focusedDay = dateOnly(day);
        _showFocusRing = false;
      });
    }
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, events);
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event,
    List<MarkdayEvent> Function(DateTime day) eventsOn,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final current = (_focusedDay != null && _isInVisibleMonth(_focusedDay!))
        ? _focusedDay!
        : _initialFocusDay();
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.tab) {
      final scope = FocusScope.of(context);
      final moved = HardwareKeyboard.instance.isShiftPressed
          ? scope.previousFocus()
          : scope.nextFocus();
      return moved ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _moveFocusTo(
        DateTime(current.year, current.month, current.day + (isRtl ? 1 : -1)),
        current,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveFocusTo(
        DateTime(current.year, current.month, current.day + (isRtl ? -1 : 1)),
        current,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveFocusTo(
        DateTime(current.year, current.month, current.day - 7),
        current,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveFocusTo(
        DateTime(current.year, current.month, current.day + 7),
        current,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      final prevMonth = addMonths(_effectiveController.month, -1);
      _moveFocusTo(_clampToMonth(current, prevMonth), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      final nextMonth = addMonths(_effectiveController.month, 1);
      _moveFocusTo(_clampToMonth(current, nextMonth), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _moveFocusTo(DateTime.now(), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _handleDayTap(current, eventsOn(current), fromKeyboard: true);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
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

    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonthHeader(
            month: controller.month,
            onPrevious: _canShow(-1) ? controller.previousMonth : null,
            onNext: _canShow(1) ? controller.nextMonth : null,
          ),
          if (widget.eventLoader != null) _buildLoadState(context, controller),
          Focus(
            focusNode: _gridFocusNode,
            autofocus: true,
            canRequestFocus: true,
            descendantsAreFocusable: false,
            onFocusChange: (hasFocus) {
              setState(() {
                _hasGridFocus = hasFocus;
                if (hasFocus) {
                  _showFocusRing = true;
                  if (_focusedDay == null || !_isInVisibleMonth(_focusedDay!)) {
                    _focusedDay = _initialFocusDay();
                  }
                }
              });
            },
            onKeyEvent: (node, event) => _handleKeyEvent(node, event, eventsOn),
            child: MonthGrid(
              month: controller.month,
              today: DateTime.now(),
              selectedDay: controller.selectedDay,
              focusedDay:
                  (_hasGridFocus && _showFocusRing) ? _focusedDay : null,
              eventsOn: singleDayEventsOn,
              isDayEnabled: _isEnabled,
              onDayTap: (day) =>
                  _handleDayTap(day, eventsOn(day), fromKeyboard: false),
              highlightWeekends: widget.highlightWeekends,
              weekLayouts: gridEvents.weekLayouts,
              firstDayOfWeek: widget.firstDayOfWeek,
              dimPastDays: widget.dimPastDays,
            ),
          ),
        ],
      ),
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
