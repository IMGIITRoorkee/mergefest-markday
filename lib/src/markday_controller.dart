import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';
import 'event_loading.dart';
import 'markday_event.dart';

/// Controls the visible month or week and selected day of a [MarkdayCalendar],
/// and holds the events its `eventLoader` has loaded.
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
  MarkdayEventLoader? _eventLoader;
  int _firstDayOfWeek = DateTime.monday;
  final _loads = MonthEventLoads();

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
    _notifyAfterFrame();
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
    _load();
    notifyListeners();
  }

  /// The events the calendar's `eventLoader` returned for [month], each one
  /// only once. Empty while they load, after a failed load, and when the
  /// calendar has no `eventLoader`.
  ///
  /// This controller notifies its listeners when they arrive, so an app can
  /// show them in its own list with a [ListenableBuilder].
  List<MarkdayEvent> get loadedEvents => _loads.eventsFor(month);

  /// Whether the events for [month] are on their way.
  bool get isLoadingEvents => _loads.isLoading(month);

  /// What the `eventLoader` threw for [month], or null if it didn't fail.
  Object? get eventsError => _loads.errorFor(month);

  /// Sets the function that loads events for the month on screen.
  ///
  /// [MarkdayCalendar] calls this with its `eventLoader`, so you don't need
  /// to. Changing the function keeps the months already loaded; call
  /// [reloadEvents] to load them again. Null forgets them. Listeners hear about
  /// a load starting after the current frame, because the calendar may be
  /// building right now.
  ///
  /// [firstDayOfWeek] matches the calendar so the loader covers the full
  /// month grid in either format. Changing it forgets the loaded months, as their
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
    if (_loads.has(month)) return;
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
    if (_eventLoader == null || eventsError == null) return;
    _load();
    notifyListeners();
  }

  /// Starts loading [month] unless it is loaded or loading already. A month
  /// whose load failed is tried again. Returns whether it started.
  bool _load() {
    final loader = _eventLoader;
    final requestedMonth = month;
    if (loader == null || !_loads.needsLoad(requestedMonth)) return false;
    final days = monthGridDays(requestedMonth, firstDayOfWeek: _firstDayOfWeek);
    final request = _loads.start(requestedMonth);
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
        if (!_disposed && _loads.finish(requestedMonth, request, events)) {
          notifyListeners();
        }
      },
      onError: (Object error) {
        if (!_disposed && _loads.fail(requestedMonth, request, error)) {
          notifyListeners();
        }
      },
    );
    return true;
  }

  void _notifyAfterFrame() {
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notificationScheduled = false;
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
    final clamped = _clampMonth(month);
    if (clamped == month) return;
    _focus = _weekStartsOn == null ? clamped : _collapseDay(clamped);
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

  /// Shows the month of [date], or the nearest month inside the limits.
  /// In week format this shows the week containing the first of that month.
  void showMonth(DateTime date) {
    final target = _clampMonth(firstOfMonth(date));
    if (_focus == target) return;
    _focus = target;
    _load();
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
    _load();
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
