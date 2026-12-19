import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';
import 'event_loading.dart';
import 'markday_event.dart';

/// Controls the visible month and the selection of a [MarkdayCalendar] (one
/// selected day, or a range of days when the calendar's `selectionMode` is
/// `MarkdaySelectionMode.range`), and holds the events its `eventLoader` has
/// loaded.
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
  MarkdayEventLoader? _eventLoader;
  int _firstDayOfWeek = DateTime.monday;
  final _loads = MonthEventLoads();

  DateTime get month => _month;
  DateTime? get selectedDay => _selectedDay;

  /// The first day of the selected range, or null when no range is picked.
  DateTime? get rangeStart => _rangeStart;

  /// The last day of the selected range. Null while only [rangeStart] has
  /// been picked. Never before [rangeStart]; equal to it for a one-day range.
  DateTime? get rangeEnd => _rangeEnd;

  /// The events the calendar's `eventLoader` returned for [month], each one
  /// only once. Empty while they load, after a failed load, and when the
  /// calendar has no `eventLoader`.
  ///
  /// This controller notifies its listeners when they arrive, so an app can
  /// show them in its own list with a [ListenableBuilder].
  List<MarkdayEvent> get loadedEvents => loadedEventsFor(_month);

  /// Like [loadedEvents], for the month that [month] is in. Doesn't start a
  /// load, so it is empty for a month that hasn't been shown yet.
  List<MarkdayEvent> loadedEventsFor(DateTime month) =>
      _loads.eventsFor(firstOfMonth(month));

  /// Whether the events for [month] are on their way.
  bool get isLoadingEvents => _loads.isLoading(_month);

  /// What the `eventLoader` threw for [month], or null if it didn't fail.
  Object? get eventsError => _loads.errorFor(_month);

  /// Sets the function that loads events for the month on screen.
  ///
  /// [MarkdayCalendar] calls this with its `eventLoader`, so you don't need
  /// to. Changing the function keeps the months already loaded; call
  /// [reloadEvents] to load them again. Null forgets them. Listeners hear about
  /// a load starting after the current frame, because the calendar may be
  /// building right now.
  ///
  /// [firstDayOfWeek] is the calendar's, so the loader is asked for exactly
  /// the days the grid shows. Changing it forgets the loaded months, as their
  /// grids now cover other days.
  void setEventLoader(
    MarkdayEventLoader? loader, {
    int firstDayOfWeek = DateTime.monday,
  }) {
    _eventLoader = loader;
    if (loader == null) {
      _loads.clear();
      return;
    }
    if (firstDayOfWeek != _firstDayOfWeek) {
      _firstDayOfWeek = firstDayOfWeek;
      _loads.clear();
    }
    // The calendar calls this on every rebuild, so a month that failed is
    // left for the retry button rather than tried again here.
    if (_loads.has(_month)) return;
    if (_load()) _notifyAfterFrame();
  }

  /// Forgets the loaded events of every month and loads [month] again, for
  /// example after the app changes events on its server.
  ///
  /// Does nothing when the calendar has no `eventLoader`.
  void reloadEvents() {
    if (_eventLoader == null) return;
    _loads.clear();
    _load();
    notifyListeners();
  }

  /// Loads [month] again if its load failed, keeping the other months. The
  /// calendar's retry button calls this.
  void retryEvents() {
    if (_eventLoader == null || _loads.errorFor(_month) == null) return;
    _load();
    notifyListeners();
  }

  /// Starts loading [month] unless it is loaded or loading already. A month
  /// whose load failed is tried again. Returns whether it started.
  bool _load() {
    final loader = _eventLoader;
    final month = _month;
    if (loader == null || !_loads.needsLoad(month)) return false;
    final days = monthGridDays(month, firstDayOfWeek: _firstDayOfWeek);
    final request = _loads.start(month);
    Future<List<MarkdayEvent>> answer;
    try {
      answer = loader(days.first, days.last);
    } catch (error, stackTrace) {
      answer = Future.error(error, stackTrace);
    }
    // An answer is kept under the month it was asked for, so one that comes
    // late never shows up as the events of the month on screen now.
    answer.then(
      (events) {
        if (!_disposed && _loads.finish(month, request, events)) {
          notifyListeners();
        }
      },
      onError: (Object error) {
        if (!_disposed && _loads.fail(month, request, error)) {
          notifyListeners();
        }
      },
    );
    return true;
  }

  void _notifyAfterFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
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
    final clamped = _clampMonth(_month);
    if (clamped == _month) return;
    _month = clamped;
    _load();
    _notifyAfterFrame();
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
    _load();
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
    _load();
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
