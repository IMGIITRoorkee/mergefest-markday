import 'package:flutter/foundation.dart';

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

  DateTime get month => _month;
  DateTime? get selectedDay => _selectedDay;

  void showMonth(DateTime month) {
    final target = firstOfMonth(month);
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
  void selectDay(DateTime day) {
    final targetDay = dateOnly(day);
    final targetMonth = firstOfMonth(targetDay);
    if (isSameDay(_selectedDay, targetDay) && _month == targetMonth) return;

    _selectedDay = targetDay;
    _month = targetMonth;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedDay == null) return;
    _selectedDay = null;
    notifyListeners();
  }
}
