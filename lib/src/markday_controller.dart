import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';

/// Controls the visible month and selected day of a [MarkdayCalendar].
class MarkdayController extends ChangeNotifier {
  MarkdayController({DateTime? initialMonth, DateTime? initialSelectedDay})
      : _month = firstOfMonth(
          initialMonth ?? initialSelectedDay ?? DateTime.now(),
        ),
        _selectedDay =
            initialSelectedDay != null ? dateOnly(initialSelectedDay) : null;

  DateTime _month;
  DateTime? _selectedDay;
  DateTime? _firstMonth;
  DateTime? _lastMonth;
  bool _disposed = false;

  DateTime get month => _month;
  DateTime? get selectedDay => _selectedDay;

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
    final clamped = _clampMonth(_month);
    if (clamped == _month) return;
    _month = clamped;
    SchedulerBinding.instance.addPostFrameCallback((_) {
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

  /// Shows [month], or the nearest month inside the calendar's limits.
  void showMonth(DateTime month) {
    final target = _clampMonth(firstOfMonth(month));
    if (_month == target) return;
    _month = target;
    notifyListeners();
  }

  void nextMonth() => showMonth(addMonths(_month, 1));

  void previousMonth() => showMonth(addMonths(_month, -1));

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
    if (isSameDay(_selectedDay, targetDay) && _month == targetMonth) {
      _selectRequests.notify();
      return;
    }

    _selectedDay = targetDay;
    _month = targetMonth;
    notifyListeners();
    _selectRequests.notify();
  }

  final _SelectRequests _selectRequests = _SelectRequests();

  /// Notifies its listeners every time [selectDay] picks a day, even when that
  /// day was already selected, after [selectedDay] has been updated.
  ///
  /// [MarkdayAgenda] listens to this to scroll to the selected day.
  Listenable get selectRequests => _selectRequests;

  void clearSelection() {
    if (_selectedDay == null) return;
    _selectedDay = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _selectRequests.dispose();
    super.dispose();
  }
}

class _SelectRequests extends ChangeNotifier {
  void notify() => notifyListeners();
}
