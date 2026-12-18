import 'package:flutter/gestures.dart' show PointerDeviceKind;

import '../date_utils.dart';
import '../event_layout.dart';
import '../markday_controller.dart';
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
    this.firstMonth,
    this.lastMonth,
    this.controller,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
    this.firstDayOfWeek = DateTime.monday,
    this.dimPastDays = false,
  }) : assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  /// If it is outside [firstMonth] and [lastMonth], the nearest month inside
  /// them is shown instead.
  final DateTime? initialMonth;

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

  /// The day each week starts on, from [DateTime.monday] to
  /// [DateTime.sunday]. Defaults to Monday.
  final int firstDayOfWeek;

  /// Fades the number and event dots of days before today. Off by default.
  ///
  /// Past days can still be tapped, and today and later days look the same.
  final bool dimPastDays;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  /// How many months the pages reach on a side that has no limit.
  static const _unlimitedMonths = 12000;
  static const _slideDuration = Duration(milliseconds: 300);
  static const _slideCurve = Curves.easeOutCubic;

  MarkdayController? _internalController;

  /// One page per month, starting at [_firstPageMonth].
  PageController? _pages;
  late DateTime _firstPageMonth;
  int? _pageCount;

  /// More than zero while the calendar moves the pages itself, so that the
  /// scroll ending is not taken as the user choosing a month.
  int _movingPages = 0;

  bool _reduceMotion = false;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  /// A day from a month outside [firstMonth] and [lastMonth] (the grid shows a
  /// few) counts as disabled, so it can't be selected or reported.
  bool _isEnabled(DateTime day) =>
      _effectiveController.canShowMonth(day) &&
      (widget.isDayEnabled?.call(day) ?? true);

  int _pageOf(DateTime month) =>
      (month.year - _firstPageMonth.year) * 12 +
      month.month -
      _firstPageMonth.month;

  DateTime _monthOn(int page) => addMonths(_firstPageMonth, page);

  static DateTime? _monthOrNull(DateTime? date) =>
      date == null ? null : firstOfMonth(date);

  /// Works out the months the pages cover from the limits, and starts the
  /// pages on the controller's month.
  void _resetPages() {
    final first = _monthOrNull(widget.firstMonth);
    final last = _monthOrNull(widget.lastMonth);
    final month = _effectiveController.month;
    _firstPageMonth = first ?? addMonths(last ?? month, -_unlimitedMonths);
    _pageCount = last == null ? null : _pageOf(last) + 1;

    final old = _pages;
    _pages = PageController(initialPage: _pageOf(month));
    // The old PageView lets go of it in the next build.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  /// Moves the pages to the controller's month: a slide to the next or
  /// previous month, and a jump to the month beside a far one first, so it
  /// doesn't slide through every month in between.
  void _showControllerMonth() {
    final pages = _pages!;
    if (!pages.hasClients) return;
    final target = _pageOf(_effectiveController.month);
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

  /// When a swipe settles, tells the controller which month it landed on.
  /// This happens once per swipe, and not at all if it settles back where it
  /// started.
  bool _handleScroll(ScrollNotification notification) {
    final pages = _pages!;
    if (notification is ScrollEndNotification &&
        notification.depth == 0 &&
        _movingPages == 0 &&
        pages.hasClients) {
      _effectiveController.showMonth(_monthOn(pages.page!.round()));
    }
    return false;
  }

  /// The height of the months on screen, blended while they slide, so that a
  /// 6-week month grows in smoothly instead of pushing everything below it.
  double _gridHeight() {
    final pages = _pages!;
    if (!pages.hasClients || !pages.position.haveDimensions) {
      return _heightOf(_effectiveController.month);
    }
    final page = pages.page!;
    final before = page.floor();
    final from = _heightOf(_monthOn(before));
    final to = _heightOf(_monthOn(before + 1));
    return from + (to - from) * (page - before);
  }

  double _heightOf(DateTime month) {
    final weekCount = _gridEventsFor(month).days.length ~/ 7;
    return MonthGrid.heightOf(
        weekCount, _gridEventsFor(month).events.weekLayouts);
  }

  /// The days and event layout of each month the calendar has been asked
  /// about, so that the pages and their heights share one calculation.
  final Map<DateTime, ({List<DateTime> days, GridEvents events})> _gridEvents =
      {};

  ({List<DateTime> days, GridEvents events}) _gridEventsFor(DateTime month) {
    if (_gridEvents.length > 24) _gridEvents.clear();
    return _gridEvents.putIfAbsent(month, () {
      final days = monthGridDays(month, firstDayOfWeek: widget.firstDayOfWeek);
      return (days: days, events: buildGridEvents(widget.events, days));
    });
  }

  bool _canShow(int offset) => _effectiveController
      .canShowMonth(addMonths(_effectiveController.month, offset));

  /// Hands the limits to the controller, which keeps itself inside them.
  void _applyMonthLimits() {
    _effectiveController.setMonthLimits(widget.firstMonth, widget.lastMonth);
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController =
          MarkdayController(initialMonth: widget.initialMonth);
    }
    _applyMonthLimits();
    _resetPages();
    _effectiveController.addListener(_handleControllerChanged);
    _scheduleClearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);
      oldController.setMonthLimits(null, null);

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

    // The events or the first day of the week may have changed.
    _gridEvents.clear();
    _applyMonthLimits();
    if (oldWidget.controller != widget.controller ||
        _monthOrNull(oldWidget.firstMonth) != _monthOrNull(widget.firstMonth) ||
        _monthOrNull(oldWidget.lastMonth) != _monthOrNull(widget.lastMonth)) {
      _resetPages();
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
    // A controller the parent owns outlives the calendar.
    widget.controller?.setMonthLimits(null, null);
    _internalController?.dispose();
    _pages!.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {});
    _showControllerMonth();
    _scheduleClearDisabledSelection();
  }

  void _handleDayTap(DateTime day, List<MarkdayEvent> events) {
    if (!_isEnabled(day)) return;
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, events);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _effectiveController;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scrollBehavior = ScrollConfiguration.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MonthHeader(
          month: controller.month,
          onPrevious: _canShow(-1) ? controller.previousMonth : null,
          onNext: _canShow(1) ? controller.nextMonth : null,
        ),
        WeekdayLabels(
          highlightWeekends: widget.highlightWeekends,
          firstDayOfWeek: widget.firstDayOfWeek,
          dimPastDays: widget.dimPastDays,
        ),
        AnimatedBuilder(
          animation: _pages!,
          builder: (context, child) =>
              SizedBox(height: _gridHeight(), child: child),
          child: ScrollConfiguration(
            // Let a mouse drag months on the web, as a finger does.
            behavior: scrollBehavior.copyWith(
              dragDevices: PointerDeviceKind.values.toSet(),
            ),
            child: NotificationListener<ScrollNotification>(
              onNotification: _handleScroll,
              child: PageView.builder(
                controller: _pages,
                itemCount: _pageCount,
                physics: _reduceMotion
                    ? _SettleAtOncePhysics(
                        parent: scrollBehavior.getScrollPhysics(context),
                      )
                    : null,
                itemBuilder: (context, page) => _buildMonth(_monthOn(page)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonth(DateTime month) {
    final controller = _effectiveController;
    final gridEvents = _gridEventsFor(month).events;
    List<MarkdayEvent> eventsOn(DateTime day) =>
        gridEvents.allEventsByDay[dateOnly(day)] ?? const [];
    List<MarkdayEvent> singleDayEventsOn(DateTime day) =>
        gridEvents.singleDayEventsByDay[dateOnly(day)] ?? const [];

    // While months of different heights slide, the taller one runs past the
    // bottom of the pages, which clip it.
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: MonthGrid(
        month: month,
        today: DateTime.now(),
        selectedDay: controller.selectedDay,
        eventsOn: singleDayEventsOn,
        isDayEnabled: _isEnabled,
        onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
        highlightWeekends: widget.highlightWeekends,
        weekLayouts: gridEvents.weekLayouts,
        firstDayOfWeek: widget.firstDayOfWeek,
      ),
    );
  }
}

/// With reduce motion on, a swipe still follows the finger, but snaps onto a
/// month as soon as it is let go instead of sliding there.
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
