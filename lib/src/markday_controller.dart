import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'date_utils.dart';
import 'day_change.dart';
import 'event_loading.dart';
import 'markday_event.dart';

/// Controls the visible month or week and the selected day or range of a
/// [MarkdayCalendar]. Holds the events its `eventLoader` has loaded.
class MarkdayController extends ChangeNotifier {
  MarkdayController({DateTime? initialMonth, DateTime? initialSelectedDay})
      : _focus = firstOfMonth(
          initialMonth ?? initialSelectedDay ?? currentTime(),
        ),
        _selectedDay =
            initialSelectedDay != null ? dateOnly(initialSelectedDay) : null;

  DateTime _focus;
  int? _weekStartsOn;
  DateTime? _selectedDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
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

  /// The date that anchors the visible week, or null in month format.
  DateTime? get weekFocus => _weekStartsOn == null ? null : _focus;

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
    final today = dateOnly(currentTime());
    return firstOfMonth(today) == month ? today : month;
  }

  /// Sets the first weekday in week format, or null for a full month.
  ///
  /// [MarkdayCalendar] calls this for you. Apps should change
  /// [MarkdayCalendar.format] and [MarkdayCalendar.firstDayOfWeek] instead.
  /// Calling this directly can leave the controller and the calendar's pages
  /// using different formats until the widget configures the controller again.
  /// Listeners are notified after the frame because the widget may be building.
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

  /// Returns the focus [offset] weeks away without moving the calendar.
  /// Returns null in month format or if the whole week is outside the limits.
  DateTime? weekTarget(int offset) {
    final start = weekStart;
    if (start == null) return null;
    if (offset == 0) return _focus;
    final edge = DateTime(
        start.year, start.month, start.day + offset * 7 + (offset < 0 ? 6 : 0));
    if (!canShowMonth(edge)) return null;
    final target = DateTime(_focus.year, _focus.month, _focus.day + offset * 7);
    return canShowMonth(target) ? target : edge;
  }

  bool get canShowNextWeek => weekTarget(1) != null;
  bool get canShowPreviousWeek => weekTarget(-1) != null;

  void nextWeek() => _moveWeek(1);

  void previousWeek() => _moveWeek(-1);

  void _moveWeek(int offset) {
    final target = weekTarget(offset);
    if (target != null) showDay(target);
  }

  /// Shows the week or month containing [day] without changing the selection.
  /// Dates outside the calendar's month limits are ignored.
  void showDay(DateTime day) {
    if (!canShowMonth(day)) return;
    final target = _weekStartsOn == null ? firstOfMonth(day) : dateOnly(day);
    if (_focus == target) return;
    final changedMonth = month != firstOfMonth(target);
    _focus = target;
    if (changedMonth) _load();
    notifyListeners();
  }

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
  List<MarkdayEvent> get loadedEvents => _loads.eventsFor(month);

  /// Like [loadedEvents], for the month that [month] is in. Doesn't start a
  /// load, so it is empty for a month that hasn't been shown yet.
  List<MarkdayEvent> loadedEventsFor(DateTime month) =>
      _loads.eventsFor(firstOfMonth(month));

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
    showDay(_clampMonth(firstOfMonth(date)));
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
  /// [MarkdayCalendar.onDaySelected]. Clears any selected range.
  ///
  /// The controller does not enforce [MarkdayCalendar.isDayEnabled] on its own;
  /// if attached to a calendar where [day] is disabled, the calendar clears the
  /// selection on the next frame even if the parent widget does not rebuild.
  ///
  /// Does nothing when [day] is in a month outside the calendar's limits.
  void selectDay(DateTime day) {
    final targetDay = dateOnly(day);
    _selectDay(
        targetDay, _weekStartsOn == null ? firstOfMonth(day) : targetDay);
  }

  /// Selects a day already on screen without moving the visible month or week.
  ///
  /// Unlike [selectDay], this keeps the current focus even when [day] is
  /// in a different month. It clears any range and ignores out-of-bounds days.
  void selectVisibleDay(DateTime day) => _selectDay(dateOnly(day), _focus);

  void _selectDay(DateTime targetDay, DateTime focus) {
    if (!canShowMonth(targetDay)) return;
    if (isSameDay(_selectedDay, targetDay) &&
        _focus == focus &&
        _rangeStart == null) {
      return;
    }

    _selectedDay = targetDay;
    _rangeStart = null;
    _rangeEnd = null;
    _focus = focus;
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
