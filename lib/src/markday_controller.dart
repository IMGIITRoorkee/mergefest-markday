import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';

/// Controls the visible month and the selection of a [MarkdayCalendar]:
/// one selected day, or a range of days when the calendar's
/// `selectionMode` is `MarkdaySelectionMode.range`.
class MarkdayController extends ChangeNotifier {
  MarkdayController({DateTime? initialMonth, DateTime? initialSelectedDay})
      : _month = firstOfMonth(
          initialMonth ?? initialSelectedDay ?? DateTime.now(),
        ),
        _selectedDay =
            initialSelectedDay != null ? dateOnly(initialSelectedDay) : null;

  DateTime _month;
  DateTime? _selectedDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  DateTime? _firstMonth;
  DateTime? _lastMonth;
  bool _disposed = false;

  DateTime get month => _month;
  DateTime? get selectedDay => _selectedDay;

  /// The first day of the selected range, or null when no range is picked.
  DateTime? get rangeStart => _rangeStart;

  /// The last day of the selected range. Null while only [rangeStart] has
  /// been picked. Never before [rangeStart]; equal to it for a one-day range.
  DateTime? get rangeEnd => _rangeEnd;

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
  /// [MarkdayCalendar.onDaySelected]. Clears any selected range.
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
    if (isSameDay(_selectedDay, targetDay) &&
        _month == targetMonth &&
        _rangeStart == null) {
      return;
    }

    _selectedDay = targetDay;
    _rangeStart = null;
    _rangeEnd = null;
    _month = targetMonth;
    notifyListeners();
  }

  /// Selects the days from [start] to [end], both included, without calling
  /// [MarkdayCalendar.onRangeSelected]. Pass no [end] to pick only the start.
  /// If [end] is before [start] the two are swapped. Clears [selectedDay].
  ///
  /// Unlike [selectDay] this does not change the visible month.
  void selectRange(DateTime start, [DateTime? end]) {
    var first = dateOnly(start);
    var last = end == null ? null : dateOnly(end);
    if (last != null && last.isBefore(first)) {
      final earlier = last;
      last = first;
      first = earlier;
    }
    if (_selectedDay == null &&
        isSameDay(_rangeStart, first) &&
        (last == null ? _rangeEnd == null : isSameDay(_rangeEnd, last))) {
      return;
    }
    _selectedDay = null;
    _rangeStart = first;
    _rangeEnd = last;
    notifyListeners();
  }

  /// Clears the selected day and the selected range.
  void clearSelection() {
    if (_selectedDay == null && _rangeStart == null) return;
    _selectedDay = null;
    _rangeStart = null;
    _rangeEnd = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
