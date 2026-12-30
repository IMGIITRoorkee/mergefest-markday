import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';

import '../date_utils.dart';
import '../day_change.dart';
import '../event_layout.dart';
import '../event_loading.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';
import 'day_cell.dart';
import 'month_grid.dart';
import 'month_header.dart';
import 'month_year_picker.dart';

enum MarkdayFormat { month, week }

/// How taps select days in a [MarkdayCalendar].
enum MarkdaySelectionMode {
  /// A tap selects one day. This is the default.
  single,

  /// Two taps select a range of days. See [MarkdayCalendar.selectionMode].
  range,
}

/// A calendar that puts a dot under each day that has events.
class MarkdayCalendar extends StatefulWidget {
  const MarkdayCalendar({
    super.key,
    this.events = const [],
    this.initialMonth,
    this.initialSelectedDay,
    this.firstMonth,
    this.lastMonth,
    this.controller,
    this.onDaySelected,
    this.onOccurrencesSelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
    this.selectionMode = MarkdaySelectionMode.single,
    this.onRangeSelected,
    this.onMonthChanged,
    this.eventLoader,
    this.loadErrorBuilder,
    this.firstDayOfWeek = DateTime.monday,
    this.dimPastDays = false,
    this.format = MarkdayFormat.month,
    this.autofocus = false,
    this.eventCountLabel = englishEventCount,
  }) : assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  /// Events the app already has. Shown with the events from [eventLoader] if
  /// there is one; an event in both shows once.
  final List<MarkdayEvent> events;

  /// Rebuild with [MarkdayFormat.week] to collapse to a single row.
  final MarkdayFormat format;

  /// Defaults to the current month. Ignored when [controller] is provided.
  /// If it is outside [firstMonth] and [lastMonth], the nearest month inside
  /// them is shown instead.
  final DateTime? initialMonth;

  /// The day that starts out selected. Only its date counts, not its time.
  ///
  /// When [initialMonth] is null the calendar opens on this day's month. If
  /// both are set, [initialMonth] decides the month shown, and the selection
  /// appears when the user moves to the month of this day.
  ///
  /// It is selected on the first frame and [onDaySelected] is not called for
  /// it. A day that [isDayEnabled] rejects, or that is outside [firstMonth]
  /// and [lastMonth], is not selected. Only the first value counts: changing
  /// it later does nothing.
  ///
  /// Not selected in [MarkdaySelectionMode.range], where a selected day would
  /// look like the start of a range that the next tap doesn't continue. The
  /// calendar still opens on this day's month when [initialMonth] is null.
  ///
  /// Ignored when [controller] is provided; give the controller an
  /// `initialSelectedDay` instead.
  final DateTime? initialSelectedDay;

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
  /// for the date of the occurrence. An event whose time is in UTC is on the
  /// day it happens in the device's time zone, as [MarkdayEvent.date] explains.
  ///
  /// Not called when code changes the selection through [MarkdayController]
  /// (such as [MarkdayController.selectDay] or [MarkdayController.clearSelection]),
  /// so programmatic updates do not trigger user tap callbacks or feedback loops.
  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  /// Fires on the same selections as [onDaySelected], with one entry per
  /// occurrence. Use its event and original start to move or restore it.
  final void Function(DateTime day, List<MarkdayOccurrence> occurrences)?
      onOccurrencesSelected;

  /// Decides whether [day] can be selected. Disabled days look faded, ignore
  /// taps and never call [onDaySelected], but still show their event dots.
  /// If the selected day becomes disabled, the selection is cleared and does
  /// not come back when the day is enabled again.
  final bool Function(DateTime day)? isDayEnabled;

  /// Colours Saturday and Sunday, their numbers and their weekday labels,
  /// with the theme's error colour. Selected days and days outside the
  /// month keep their usual look.
  final bool highlightWeekends;

  /// Whether a tap selects one day or builds a range of days.
  ///
  /// In [MarkdaySelectionMode.range]:
  /// - The first tap sets the start of a new range and calls
  ///   [onRangeSelected] with a null end.
  /// - The second tap sets the end. If it is before the start, the two swap,
  ///   so the start is always the earlier day. Tapping the start again makes
  ///   a one-day range, where start and end are the same day.
  /// - A third tap starts a new range, like the first.
  /// - Disabled days (see [isDayEnabled]) can't be tapped, so they are never
  ///   the start or the end. A disabled day between them stays in the range:
  ///   it looks faded inside the band and [onRangeSelected] still reports the
  ///   whole range, so skip such days yourself if you need to. If the start
  ///   or the end becomes disabled, the range is cleared.
  /// - The range is kept in the [controller], so it stays while the user moves
  ///   to other months. A faded day from the month before or after can be
  ///   tapped too, and doing so does not change the month.
  /// - [onDaySelected] is not called.
  ///
  /// Changing [selectionMode] clears the selection, in either direction.
  final MarkdaySelectionMode selectionMode;

  /// Called in [MarkdaySelectionMode.range] after each tap, with the first
  /// and last day of the range. [end] is null while only the start has been
  /// picked.
  ///
  /// Not called when code changes the range through
  /// [MarkdayController.selectRange] or [MarkdayController.clearSelection].
  final void Function(DateTime start, DateTime? end)? onRangeSelected;

  /// Called with the first day of the month on screen whenever it changes:
  /// by a swipe, the arrows, the keyboard, or [MarkdayController]. In
  /// [MarkdayFormat.week] that's the month of the first day of the visible
  /// week, so moving within a week doesn't call it. It can also stay silent
  /// when [MarkdayController.nextMonth] or Page Down moves to a week that
  /// starts in the same month, so in week format read
  /// [MarkdayController.weekStart] rather than [MarkdayController.month].
  ///
  /// Not called when the calendar first appears, so read the month it opens
  /// on from [MarkdayController.month] or [initialMonth]. To load a month's
  /// events, use [eventLoader] instead, which also covers the leading and
  /// trailing days of the grid.
  final ValueChanged<DateTime>? onMonthChanged;

  /// Loads the events of each month as the user moves to it, for apps that
  /// get their events from a server.
  ///
  /// It receives the full month grid's date range in both formats. A thin bar under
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

  /// Fades the number, event dots, and multi-day bar segments of days before
  /// today. Off by default.
  ///
  /// Bars crossing today fade only up to yesterday while keeping their title
  /// once on the unfaded part. Past days can still be tapped, and today and
  /// later days look the same.
  final bool dimPastDays;

  /// Whether the calendar grid should request focus when first mounted.
  final bool autofocus;

  /// What a screen reader says for the number of events on a day. It is only
  /// called with 1 or more.
  ///
  /// Flutter's localizations have no words for this, so it defaults to
  /// English. Pass your app's localized plural to translate it.
  final String Function(int count) eventCountLabel;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar>
    with RebuildOnNewDay {
  /// How many months the pages reach on a side that has no limit.
  static const _unlimitedMonths = 12000;
  static const _slideDuration = Duration(milliseconds: 300);
  static const _slideCurve = Curves.easeOutCubic;

  MarkdayController? _internalController;
  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'MarkdayCalendarGrid');
  DateTime? _focusedDay;
  bool _hasGridFocus = false;
  bool _showFocusRing = false;

  /// Pages start on the first of the month or the first weekday.
  PageController? _pages;
  late DateTime _firstPage;
  int? _pageCount;

  /// The page that the controller most recently requested.
  late DateTime _pageStart;

  /// The month last reported to [MarkdayCalendar.onMonthChanged], so it's
  /// called once per change and not for the month the calendar opens on.
  late DateTime _reportedMonth;

  /// Set while the format changes, so the month that change shows isn't
  /// reported, the same as when the calendar first appears.
  bool _formatChanging = false;

  /// More than zero while the calendar moves the pages itself, so that the
  /// scroll ending is not taken as a swipe.
  int _movingPages = 0;

  bool _reduceMotion = false;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  /// A day from a month outside [firstMonth] and [lastMonth] (the grid shows a
  /// few) counts as disabled, so it can't be selected or reported.
  bool _isEnabled(DateTime day) =>
      _effectiveController.canShowMonth(day) &&
      (widget.isDayEnabled?.call(day) ?? true);

  bool get _weekly => widget.format == MarkdayFormat.week;

  DateTime get _visibleStart =>
      _effectiveController.weekStart ?? _effectiveController.month;

  /// The month on screen: in week format, the month of the week's first day,
  /// so selecting or focusing another day in the same week doesn't count.
  DateTime get _shownMonth => firstOfMonth(_visibleStart);

  int _pageOf(DateTime date) => _weekly
      ? (dayNumber(date) - dayNumber(_firstPage)) ~/ 7
      : (date.year - _firstPage.year) * 12 + date.month - _firstPage.month;

  DateTime _startOn(int page) => _weekly
      ? DateTime(_firstPage.year, _firstPage.month, _firstPage.day + page * 7)
      : addMonths(_firstPage, page);

  // A week can straddle two months. Use the same anchor as the arrows so
  // the event cache and the month opened on expansion agree after a swipe.
  DateTime _focusFor(DateTime start) {
    if (!_weekly) return start;
    final offset = (dayNumber(start) - dayNumber(_visibleStart)) ~/ 7;
    return _effectiveController.weekTarget(offset) ?? start;
  }

  static DateTime? _monthOrNull(DateTime? date) =>
      date == null ? null : firstOfMonth(date);

  /// Include partial weeks at both ends of the allowed month range.
  void _resetPages() {
    final first = _monthOrNull(widget.firstMonth);
    final last = _monthOrNull(widget.lastMonth);
    _pageStart = _visibleStart;
    _firstPage = first ?? addMonths(last ?? _pageStart, -_unlimitedMonths);
    if (_weekly) {
      final offset = (_firstPage.weekday - widget.firstDayOfWeek) % 7;
      _firstPage =
          DateTime(_firstPage.year, _firstPage.month, _firstPage.day - offset);
    }
    _pageCount = last == null
        ? null
        : _pageOf(DateTime(last.year, last.month + 1, 0)) + 1;

    final old = _pages;
    _pages = PageController(initialPage: _pageOf(_pageStart), keepPage: false);
    // The old PageView lets go of it in the next build.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  /// Slide one page, jumping next to the target first for longer moves.
  void _showControllerPage() {
    final pages = _pages!;
    if (!pages.hasClients) return;
    final start = _visibleStart;
    // The controller also notifies when events load or the selection changes,
    // which must not pull the pages away from a swipe.
    if (start == _pageStart) return;
    _pageStart = start;
    final target = _pageOf(start);
    if (target < 0 || (_pageCount != null && target >= _pageCount!)) {
      _resetPages();
      return;
    }
    final current = pages.page!;
    if (current == target) return;

    if (_reduceMotion) {
      _movePages(() => pages.jumpToPage(target));
      return;
    }
    if ((target - current).abs() > 1) {
      _movePages(
        () => pages.jumpToPage(target > current ? target - 1 : target + 1),
      );
    }
    _movingPages++;
    pages
        .animateToPage(target, duration: _slideDuration, curve: _slideCurve)
        .whenComplete(() => _movingPages--);
  }

  void _movePages(VoidCallback move) {
    _movingPages++;
    move();
    _movingPages--;
  }

  /// When a swipe settles, tells the controller which page it landed on.
  /// This happens once per swipe, and not at all if it settles back where it
  /// started.
  bool _handleScroll(ScrollNotification notification) {
    final pages = _pages!;
    if (notification is ScrollEndNotification &&
        notification.depth == 0 &&
        _movingPages == 0 &&
        pages.hasClients) {
      final start = _startOn(pages.page!.round());
      if (start != _visibleStart) {
        _effectiveController.showDay(_focusFor(start));
      }
    }
    return false;
  }

  /// The height of the grids on screen, blended while they slide, so that a
  /// 6-week month grows in smoothly instead of pushing everything below it.
  double _gridHeight() {
    final pages = _pages!;
    if (!pages.hasClients || !pages.position.haveDimensions) {
      return _heightOf(_visibleStart);
    }
    final page = pages.page!;
    final before = page.floor();
    final from = _heightOf(_startOn(before));
    final to = _heightOf(_startOn(before + 1));
    return from + (to - from) * (page - before);
  }

  double _heightOf(DateTime start) {
    final grid = _gridEventsFor(start);
    return MonthGrid.heightOf(grid.days.length ~/ 7, grid.events.weekLayouts);
  }

  /// The days and event layout of each page the calendar has been asked
  /// about, so that the pages and their heights share one calculation.
  final Map<DateTime, ({List<DateTime> days, GridEvents events})> _gridEvents =
      {};

  ({List<DateTime> days, GridEvents events}) _gridEventsFor(DateTime start) {
    if (_gridEvents.length > 24) _gridEvents.clear();
    return _gridEvents.putIfAbsent(start, () {
      final days = _weekly
          ? List.generate(
              7, (i) => DateTime(start.year, start.month, start.day + i))
          : monthGridDays(start, firstDayOfWeek: widget.firstDayOfWeek);
      final shown = widget.eventLoader == null
          ? widget.events
          : withoutRepeats([
              ...widget.events,
              ..._effectiveController.loadedEventsFor(_focusFor(start)),
            ]);
      return (days: days, events: buildGridEvents(shown, days));
    });
  }

  void _configureController() {
    _effectiveController.setMonthLimits(widget.firstMonth, widget.lastMonth);
    _effectiveController.setWeekFormat(
      widget.format == MarkdayFormat.week ? widget.firstDayOfWeek : null,
    );
    _effectiveController.setEventLoader(
      widget.eventLoader,
      firstDayOfWeek: widget.firstDayOfWeek,
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      // A range starts with a tap, so a day that is already selected would
      // look like the start of a range that isn't there. Range mode still
      // opens on the day's month.
      final isSingle = widget.selectionMode == MarkdaySelectionMode.single;
      _internalController = MarkdayController(
        initialMonth: widget.initialMonth ?? widget.initialSelectedDay,
        initialSelectedDay: isSingle ? widget.initialSelectedDay : null,
      );
    }
    _configureController();
    _resetPages();
    _reportedMonth = _shownMonth;
    _effectiveController.addListener(_handleControllerChanged);
    _scheduleClearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.format != widget.format) {
      _formatChanging = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _formatChanging = false;
        _reportedMonth = _shownMonth;
      });
    }
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);
      oldController.setMonthLimits(null, null);
      oldController.setWeekFormat(null);
      oldController.setEventLoader(null);

      if (widget.controller == null) {
        _internalController ??= MarkdayController(
          initialMonth: oldController.month,
          initialSelectedDay: oldController.selectedDay,
        );
        final start = oldController.rangeStart;
        if (start != null) {
          _internalController!.selectRange(start, oldController.rangeEnd);
        }
      } else {
        _internalController?.dispose();
        _internalController = null;
      }

      _effectiveController.addListener(_handleControllerChanged);
      // A new controller can show another month. Tell the app after this
      // frame, since its callback may call setState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reportMonthChange();
      });
    }

    // The events or the first day of the week may have changed.
    _gridEvents.clear();
    _configureController();
    if (oldWidget.controller != widget.controller ||
        oldWidget.format != widget.format ||
        oldWidget.firstDayOfWeek != widget.firstDayOfWeek ||
        _monthOrNull(oldWidget.firstMonth) != _monthOrNull(widget.firstMonth) ||
        _monthOrNull(oldWidget.lastMonth) != _monthOrNull(widget.lastMonth)) {
      _resetPages();
    }
    if (oldWidget.selectionMode != widget.selectionMode) {
      _scheduleClearSelection();
    } else {
      _scheduleClearDisabledSelection();
    }
  }

  /// Whether the selected day, or the start or end of the selected range,
  /// is disabled.
  bool _hasDisabledSelection() {
    final controller = _effectiveController;
    for (final day in [
      controller.selectedDay,
      controller.rangeStart,
      controller.rangeEnd,
    ]) {
      if (day != null && !_isEnabled(day)) return true;
    }
    return false;
  }

  /// Clears the selection when [MarkdayCalendar.selectionMode] changes, as a
  /// day picked in one mode means nothing in the other. A controller the
  /// parent owns is cleared after this frame, since the parent may be
  /// building with it right now; until then the band isn't drawn in single
  /// mode anyway.
  void _scheduleClearSelection() {
    bool hasSelection() {
      final controller = _effectiveController;
      return controller.selectedDay != null || controller.rangeStart != null;
    }

    if (!hasSelection()) return;
    if (widget.controller == null) {
      _effectiveController.clearSelection();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && hasSelection()) _effectiveController.clearSelection();
    });
  }

  void _scheduleClearDisabledSelection() {
    if (!_hasDisabledSelection()) return;
    if (widget.controller == null) {
      _effectiveController.clearSelection();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_hasDisabledSelection()) _effectiveController.clearSelection();
    });
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    // A controller the parent owns outlives the calendar.
    widget.controller?.setMonthLimits(null, null);
    widget.controller?.setWeekFormat(null);
    widget.controller?.setEventLoader(null);
    _internalController?.dispose();
    _pages!.dispose();
    _gridFocusNode.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {
      // Loaded events arrive through the controller.
      _gridEvents.clear();
      if (_hasGridFocus && _showFocusRing && _focusedDay != null) {
        _focusedDay = _effectiveController.weekFocus ??
            _clampToMonth(_focusedDay!, _effectiveController.month);
      }
    });
    _showControllerPage();
    _scheduleClearDisabledSelection();
    _reportMonthChange();
  }

  void _reportMonthChange() {
    final month = _shownMonth;
    if (month == _reportedMonth) return;
    if (_formatChanging) {
      _reportedMonth = month;
      return;
    }
    _reportedMonth = month;
    widget.onMonthChanged?.call(month);
  }

  DateTime get _currentFocusDay {
    final weekFocus = _effectiveController.weekFocus;
    if (weekFocus != null) return weekFocus;
    final month = _effectiveController.month;
    final focused = _focusedDay;
    if (focused != null && firstOfMonth(focused) == month) return focused;
    final selected = _effectiveController.selectedDay;
    final today = dateOnly(currentTime());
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
    final controller = _effectiveController;
    setState(() {
      _focusedDay = controller.canShowMonth(normalized) ? normalized : current;
      _showFocusRing = true;
    });
    controller.showDay(normalized);
  }

  void _handleDayTap(
    DateTime day,
    DateTime pageStart, {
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
    if (widget.selectionMode == MarkdaySelectionMode.range) {
      _handleRangeTap(day);
      return;
    }
    final grid = _gridEventsFor(pageStart).events;
    final key = dateOnly(day);
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, grid.allEventsByDay[key] ?? const []);
    widget.onOccurrencesSelected
        ?.call(day, List.unmodifiable(grid.occurrencesByDay[key] ?? const []));
  }

  Future<void> _showMonthPicker() async {
    final selectedMonth = await showDialog<DateTime>(
      context: context,
      builder: (context) => MonthYearPicker(
        initialMonth: _effectiveController.month,
        isMonthEnabled: _effectiveController.canShowMonth,
      ),
    );

    if (selectedMonth != null && mounted) {
      _effectiveController.showMonth(selectedMonth);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final current = _currentFocusDay;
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
      final prevMonth = addMonths(current, -1);
      _moveFocusTo(_clampToMonth(current, prevMonth), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      final nextMonth = addMonths(current, 1);
      _moveFocusTo(_clampToMonth(current, nextMonth), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _moveFocusTo(currentTime(), current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _handleDayTap(
        current,
        _visibleStart,
        fromKeyboard: true,
      );
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _handleRangeTap(DateTime day) {
    final controller = _effectiveController;
    final start = controller.rangeStart;
    if (start != null && controller.rangeEnd == null) {
      controller.selectRange(start, day);
    } else {
      controller.selectRange(day);
    }
    widget.onRangeSelected?.call(controller.rangeStart!, controller.rangeEnd);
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
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scrollBehavior = ScrollConfiguration.of(context);
    final start = controller.weekStart;
    final VoidCallback? previous;
    final VoidCallback? next;
    if (start == null) {
      previous = controller.canShowMonth(addMonths(controller.month, -1))
          ? controller.previousMonth
          : null;
      next = controller.canShowMonth(addMonths(controller.month, 1))
          ? controller.nextMonth
          : null;
    } else {
      previous =
          controller.canShowPreviousWeek ? controller.previousWeek : null;
      next = controller.canShowNextWeek ? controller.nextWeek : null;
    }
    final today = currentTime();
    final canGoToToday = controller.canShowMonth(today) &&
        (start == null
            ? controller.month != firstOfMonth(today)
            : !_gridEventsFor(start).days.contains(dateOnly(today)));

    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonthHeader(
            month: controller.month,
            weekStart: start,
            onPrevious: previous,
            onNext: next,
            onMonthTap: _showMonthPicker,
            onToday:
                canGoToToday ? () => controller.showDay(currentTime()) : null,
          ),
          if (widget.eventLoader != null) _buildLoadState(context, controller),
          WeekdayLabels(
            highlightWeekends: widget.highlightWeekends,
            firstDayOfWeek: widget.firstDayOfWeek,
          ),
          Focus(
            focusNode: _gridFocusNode,
            autofocus: widget.autofocus,
            canRequestFocus: true,
            descendantsAreFocusable: false,
            onFocusChange: (hasFocus) {
              setState(() {
                _hasGridFocus = hasFocus;
                if (hasFocus) {
                  _showFocusRing = true;
                  _focusedDay = _currentFocusDay;
                }
              });
            },
            onKeyEvent: _handleKeyEvent,
            child: AnimatedSize(
              alignment: Alignment.topCenter,
              duration: _reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              child: AnimatedBuilder(
                animation: _pages!,
                builder: (context, child) =>
                    SizedBox(height: _gridHeight(), child: child),
                child: ScrollConfiguration(
                  // Let a mouse drag pages on the web, as a finger does.
                  behavior: scrollBehavior.copyWith(
                    dragDevices: PointerDeviceKind.values.toSet(),
                  ),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _handleScroll,
                    child: PageView.builder(
                      key: ObjectKey(_pages),
                      controller: _pages,
                      itemCount: _pageCount,
                      physics: _reduceMotion
                          ? _SettleAtOncePhysics(
                              parent: scrollBehavior.getScrollPhysics(context),
                            )
                          : null,
                      itemBuilder: (context, page) =>
                          _buildPage(_startOn(page)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(DateTime start) {
    final controller = _effectiveController;
    final isRange = widget.selectionMode == MarkdaySelectionMode.range;
    final grid = _gridEventsFor(start);
    List<MarkdayEvent> singleDayEventsOn(DateTime day) =>
        grid.events.singleDayEventsByDay[dateOnly(day)] ?? const [];

    // While pages of different heights slide, the taller one runs past the
    // bottom of the pages, which clip it.
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: MonthGrid(
        days: grid.days,
        month: firstOfMonth(_focusFor(start)),
        today: currentTime(),
        selectedDay: controller.selectedDay,
        // The page sliding beside this month can show the same day.
        focusedDay: _hasGridFocus && _showFocusRing && start == _visibleStart
            ? _currentFocusDay
            : null,
        rangeStart: isRange ? controller.rangeStart : null,
        rangeEnd: isRange ? controller.rangeEnd : null,
        eventsOn: singleDayEventsOn,
        eventCountOn: (day) =>
            grid.events.allEventsByDay[dateOnly(day)]?.length ?? 0,
        eventCountLabel: widget.eventCountLabel,
        isDayEnabled: _isEnabled,
        onDayTap: (day) => _handleDayTap(day, start),
        highlightWeekends: widget.highlightWeekends,
        weekLayouts: grid.events.weekLayouts,
        firstDayOfWeek: widget.firstDayOfWeek,
        dimPastDays: widget.dimPastDays,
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

/// With reduce motion on, a swipe still follows the finger, but snaps onto a
/// page as soon as it is let go instead of sliding there.
class _SettleAtOncePhysics extends ScrollPhysics {
  const _SettleAtOncePhysics({super.parent});

  @override
  _SettleAtOncePhysics applyTo(ScrollPhysics? ancestor) =>
      _SettleAtOncePhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: 1e6,
      );
}
