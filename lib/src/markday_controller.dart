import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';

/// Controls the visible month or week and selected day of a [MarkdayCalendar].
class MarkdayController extends ChangeNotifier {
  MarkdayController({DateTime? initialMonth, DateTime? initialSelectedDay})
      : _focus = firstOfMonth(
          initialMonth ?? initialSelectedDay ?? DateTime.now(),
        ),
        _selectedDay =
            initialSelectedDay != null ? dateOnly(initialSelectedDay) : null;

  DateTime _focus;
  int? _weekStartsOn;
  DateTime? _selectedDay;
  DateTime? _firstMonth;
  DateTime? _lastMonth;
  bool _notificationScheduled = false;
  bool _disposed = false;

  /// The month that will open when the calendar expands.
  DateTime get month => firstOfMonth(_focus);
  DateTime? get selectedDay => _selectedDay;

  /// First day of the visible week, or null in month format.
  DateTime? get weekStart {
    final first = _weekStartsOn;
    if (first == null) return null;
    final offset = (_focus.weekday - first) % 7;
    return DateTime(_focus.year, _focus.month, _focus.day - offset);
  }

  DateTime _collapseDay(DateTime month) {
    final selected = _selectedDay;
    if (selected != null && firstOfMonth(selected) == month) return selected;
    final today = dateOnly(DateTime.now());
    return firstOfMonth(today) == month ? today : month;
  }

  /// Called by the calendar with its first weekday, or null for a full month.
  void setWeekFormat(int? firstDayOfWeek) {
    if (firstDayOfWeek == _weekStartsOn) return;
    if (firstDayOfWeek == null) {
      _focus = month;
    } else if (_weekStartsOn == null) {
      _focus = _collapseDay(month);
    }
    _weekStartsOn = firstDayOfWeek;
    _notifyAfterBuild();
  }

  DateTime? _weekTarget(int offset) {
    final start = weekStart;
    if (start == null) return null;
    final edge =
        DateTime(start.year, start.month, start.day + (offset > 0 ? 7 : -1));
    if (!canShowMonth(edge)) return null;
    final target = DateTime(_focus.year, _focus.month, _focus.day + offset * 7);
    return canShowMonth(target) ? target : edge;
  }

  bool get canShowNextWeek => _weekTarget(1) != null;
  bool get canShowPreviousWeek => _weekTarget(-1) != null;

  void nextWeek() => _moveWeek(1);

  void previousWeek() => _moveWeek(-1);

  void _moveWeek(int offset) {
    final target = _weekTarget(offset);
    if (target == null) return;
    _focus = target;
    notifyListeners();
  }

  /// Whether [month] is inside the limits of the calendar this controller is
  /// attached to. Always true when the calendar has no limits.
  bool canShowMonth(DateTime month) {
    final target = firstOfMonth(month);
    return target == _clampMonth(target);
  }

  /// Sets the earliest and latest month this controller can show.
  ///
  /// [MarkdayCalendar] calls this with its `firstMonth` and `lastMonth`, so
  /// you don't need to. If the current month is outside the new limits it
  /// moves to the nearest month inside them. Listeners hear about that after
  /// the current frame, because the calendar may be building right now.
  void setMonthLimits(DateTime? first, DateTime? last) {
    _firstMonth = first == null ? null : firstOfMonth(first);
    _lastMonth = last == null ? null : firstOfMonth(last);
    final clamped = _clampMonth(month);
    if (clamped == month) return;
    _focus = _weekStartsOn == null ? clamped : _collapseDay(clamped);
    _notifyAfterBuild();
  }

  void _notifyAfterBuild() {
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notificationScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  /// [month], a first of the month, moved inside the limits.
  DateTime _clampMonth(DateTime month) {
    final first = _firstMonth;
    final last = _lastMonth;
    if (first != null && month.isBefore(first)) return first;
    if (last != null && month.isAfter(last)) return last;
    return month;
  }

  /// Shows the month of [date], or the nearest month inside the limits.
  /// In week format this shows the week containing the first of that month.
  void showMonth(DateTime date) {
    final target = _clampMonth(firstOfMonth(date));
    if (_focus == target) return;
    _focus = target;
    notifyListeners();
  }

  void nextMonth() {
    final next = addMonths(month, 1);
    if (canShowMonth(next)) showMonth(next);
  }

  void previousMonth() {
    final previous = addMonths(month, -1);
    if (canShowMonth(previous)) showMonth(previous);
  }

  /// Selects [day] and switches to its month without calling
  /// [MarkdayCalendar.onDaySelected].
  ///
  /// The controller does not enforce [MarkdayCalendar.isDayEnabled] on its own;
  /// if attached to a calendar where [day] is disabled, the calendar clears the
  /// selection on the next frame even if the parent widget does not rebuild.
  ///
  /// Does nothing when [day] is in a month outside the calendar's limits.
  void selectDay(DateTime day) {
    final targetDay = dateOnly(day);
    final targetMonth = firstOfMonth(targetDay);
    if (!canShowMonth(targetMonth)) return;
    final focus = _weekStartsOn == null ? targetMonth : targetDay;
    if (isSameDay(_selectedDay, targetDay) && _focus == focus) return;

    _selectedDay = targetDay;
    _focus = focus;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedDay == null) return;
    _selectedDay = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
