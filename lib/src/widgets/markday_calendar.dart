import 'package:flutter/services.dart';

import '../date_utils.dart';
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
    this.onDaySelected,
    this.isDayEnabled,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month.
  final DateTime? initialMonth;

  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  /// Decides whether [day] can be selected. Disabled days look faded, ignore
  /// taps and never call [onDaySelected], but still show their event dots.
  /// If the selected day becomes disabled, the selection is cleared and does
  /// not come back when the day is enabled again.
  final bool Function(DateTime day)? isDayEnabled;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  late DateTime _month = firstOfMonth(widget.initialMonth ?? DateTime.now());
  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'MarkdayCalendarGrid');
  DateTime? _selectedDay;
  DateTime? _focusedDay;
  bool _hasGridFocus = false;

  bool _isEnabled(DateTime day) => widget.isDayEnabled?.call(day) ?? true;

  @override
  void initState() {
    super.initState();
    _clearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _clearDisabledSelection();
  }

  @override
  void dispose() {
    _gridFocusNode.dispose();
    super.dispose();
  }

  void _clearDisabledSelection() {
    final selected = _selectedDay;
    if (selected != null && !_isEnabled(selected)) {
      _selectedDay = null;
    }
  }

  void _changeMonth(DateTime newMonth) {
    setState(() {
      _month = firstOfMonth(newMonth);
      if (_hasGridFocus && _focusedDay != null) {
        _focusedDay = _clampToMonth(_focusedDay!, _month);
      }
    });
  }

  DateTime _initialFocusDay() {
    final today = dateOnly(DateTime.now());
    if (_selectedDay != null &&
        _selectedDay!.year == _month.year &&
        _selectedDay!.month == _month.month) {
      return _selectedDay!;
    }
    if (today.year == _month.year && today.month == _month.month) {
      return today;
    }
    return _month;
  }

  DateTime _clampToMonth(DateTime day, DateTime targetMonth) {
    final lastDayOfTarget =
        DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final clampedDay = day.day > lastDayOfTarget ? lastDayOfTarget : day.day;
    return DateTime(targetMonth.year, targetMonth.month, clampedDay);
  }

  void _moveFocusTo(DateTime target) {
    final normalized = dateOnly(target);
    setState(() {
      _focusedDay = normalized;
      _month = firstOfMonth(normalized);
    });
  }

  void _selectDay(DateTime day, List<MarkdayEvent> events) {
    if (!_isEnabled(day)) return;
    _gridFocusNode.requestFocus();
    setState(() {
      _selectedDay = dateOnly(day);
      _focusedDay = dateOnly(day);
      _month = firstOfMonth(day);
    });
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
      final prevMonth = addMonths(_month, -1);
      _moveFocusTo(_clampToMonth(current, prevMonth));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      final nextMonth = addMonths(_month, 1);
      _moveFocusTo(_clampToMonth(current, nextMonth));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _moveFocusTo(DateTime.now());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _selectDay(current, eventsOn(current));
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final eventsByDay = <DateTime, List<MarkdayEvent>>{};
    for (final event in widget.events) {
      eventsByDay.putIfAbsent(dateOnly(event.date), () => []).add(event);
    }
    List<MarkdayEvent> eventsOn(DateTime day) =>
        eventsByDay[dateOnly(day)] ?? const [];

    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonthHeader(
            month: _month,
            onPrevious: () => _changeMonth(addMonths(_month, -1)),
            onNext: () => _changeMonth(addMonths(_month, 1)),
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
              month: _month,
              today: DateTime.now(),
              selectedDay: _selectedDay,
              focusedDay: _hasGridFocus ? _focusedDay : null,
              eventsOn: eventsOn,
              isDayEnabled: _isEnabled,
              onDayTap: (day) => _selectDay(day, eventsOn(day)),
            ),
          ),
        ],
      ),
    );
  }
}
