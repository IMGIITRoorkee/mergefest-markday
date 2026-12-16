import 'package:flutter/services.dart';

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
    this.controller,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  final DateTime? initialMonth;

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

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  MarkdayController? _internalController;
  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'MarkdayCalendarGrid');
  DateTime? _focusedDay;
  bool _hasGridFocus = false;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  bool _isEnabled(DateTime day) => widget.isDayEnabled?.call(day) ?? true;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController =
          MarkdayController(initialMonth: widget.initialMonth);
    }
    _effectiveController.addListener(_handleControllerChanged);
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
    _gridFocusNode.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {
      if (_hasGridFocus && _focusedDay != null) {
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

  void _moveFocusTo(DateTime target) {
    final normalized = dateOnly(target);
    _focusedDay = normalized;
    final targetMonth = firstOfMonth(normalized);
    if (_effectiveController.month != targetMonth) {
      _effectiveController.showMonth(targetMonth);
    } else {
      setState(() {});
    }
  }

  void _handleDayTap(DateTime day, List<MarkdayEvent> events) {
    if (!_isEnabled(day)) return;
    _gridFocusNode.requestFocus();
    _focusedDay = dateOnly(day);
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

    final current = _focusedDay ?? _initialFocusDay();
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
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveFocusTo(
        DateTime(current.year, current.month, current.day + (isRtl ? -1 : 1)),
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveFocusTo(DateTime(current.year, current.month, current.day - 7));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveFocusTo(DateTime(current.year, current.month, current.day + 7));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      final prevMonth = addMonths(_effectiveController.month, -1);
      _moveFocusTo(_clampToMonth(current, prevMonth));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      final nextMonth = addMonths(_effectiveController.month, 1);
      _moveFocusTo(_clampToMonth(current, nextMonth));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _moveFocusTo(DateTime.now());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _handleDayTap(current, eventsOn(current));
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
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

    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonthHeader(
            month: controller.month,
            onPrevious: controller.previousMonth,
            onNext: controller.nextMonth,
          ),
          Focus(
            focusNode: _gridFocusNode,
            canRequestFocus: true,
            descendantsAreFocusable: false,
            onFocusChange: (hasFocus) {
              setState(() {
                _hasGridFocus = hasFocus;
                if (hasFocus) {
                  _focusedDay ??= _initialFocusDay();
                }
              });
            },
            onKeyEvent: (node, event) => _handleKeyEvent(node, event, eventsOn),
            child: MonthGrid(
              month: controller.month,
              today: DateTime.now(),
              selectedDay: controller.selectedDay,
              focusedDay: _hasGridFocus ? _focusedDay : null,
              eventsOn: eventsOn,
              isDayEnabled: _isEnabled,
              onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
              highlightWeekends: widget.highlightWeekends,
            ),
          ),
        ],
      ),
    );
  }
}
