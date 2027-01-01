import 'dart:math';

import '../date_utils.dart';
import '../day_change.dart';
import '../event_layout.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import 'day_cell.dart';
import 'month_grid.dart';
import 'month_header.dart';

/// A vertically scrolling list of weeks. Give it a bounded height.
///
/// The last in-range day of the top week determines the current month.
/// This puts the week containing the 1st at the top after a month jump.
/// Scrolling keeps the selection, and tapping a day keeps the scroll position.
class MarkdayContinuousCalendar extends StatefulWidget {
  MarkdayContinuousCalendar({
    super.key,
    required this.controller,
    required this.firstMonth,
    required this.lastMonth,
    this.events = const [],
    this.firstDayOfWeek = DateTime.monday,
    this.highlightWeekends = true,
    this.isDayEnabled,
    this.onDaySelected,
    this.eventCountLabel = englishEventCount,
  })  : assert(!firstOfMonth(firstMonth).isAfter(firstOfMonth(lastMonth))),
        assert(firstDayOfWeek >= DateTime.monday &&
            firstDayOfWeek <= DateTime.sunday);

  /// Use a dedicated controller. Do not share it with a `MarkdayCalendar`.
  /// This view sets month format and applies [firstMonth] and [lastMonth].
  /// It clears the limits when detached from this controller.
  final MarkdayController controller;
  final DateTime firstMonth;
  final DateTime lastMonth;
  final List<MarkdayEvent> events;
  final int firstDayOfWeek;
  final bool highlightWeekends;
  final bool Function(DateTime day)? isDayEnabled;
  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  /// What a screen reader says for the number of events on a day. It is only
  /// called with 1 or more. Defaults to English.
  final String Function(int count) eventCountLabel;

  @override
  State<MarkdayContinuousCalendar> createState() => _ContinuousCalendarState();
}

class _ContinuousCalendarState extends State<MarkdayContinuousCalendar>
    with RebuildOnNewDay {
  static const _labelHeight = 22.0;
  static const _weekHeight = MonthGrid.rowHeight + _labelHeight;
  late ScrollController _scroll;
  late DateTime _start;
  late DateTime _month;

  MarkdayController get _controller => widget.controller;
  DateTime get _end =>
      DateTime(widget.lastMonth.year, widget.lastMonth.month + 1, 0);
  int _index(DateTime day) => (dayNumber(day) - dayNumber(_start)) ~/ 7;
  DateTime _day(int index, int column) =>
      DateTime(_start.year, _start.month, _start.day + index * 7 + column);

  @override
  void initState() {
    super.initState();
    _configure();
    _controller.addListener(_onControllerChanged);
  }

  void _configure({DateTime? anchor, double offset = 0}) {
    _controller.setWeekFormat(null);
    _controller.setMonthLimits(widget.firstMonth, widget.lastMonth);
    _month = _controller.month;
    final first = firstOfMonth(widget.firstMonth);
    final leading = (first.weekday - widget.firstDayOfWeek) % 7;
    _start = DateTime(first.year, first.month, 1 - leading);
    final keepWeek = anchor != null && _controller.canShowMonth(anchor);
    _scroll = ScrollController(
      keepScrollOffset: false,
      initialScrollOffset: keepWeek
          ? _index(anchor) * _weekHeight + offset
          : _index(_month) * _weekHeight,
    )..addListener(_onScroll);
  }

  @override
  void didUpdateWidget(MarkdayContinuousCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reset = oldWidget.controller != _controller ||
        oldWidget.firstDayOfWeek != widget.firstDayOfWeek;
    if (reset ||
        oldWidget.firstMonth != widget.firstMonth ||
        oldWidget.lastMonth != widget.lastMonth) {
      oldWidget.controller.removeListener(_onControllerChanged);
      if (oldWidget.controller != _controller) {
        oldWidget.controller.setMonthLimits(null, null);
      }
      final pixels = max(0.0, _scroll.offset);
      final anchor = reset ? null : _day(pixels ~/ _weekHeight, 6);
      _scroll.dispose();
      _configure(anchor: anchor, offset: pixels % _weekHeight);
      _controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.setMonthLimits(null, null);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final index = (_scroll.offset ~/ _weekHeight).clamp(0, _index(_end));
    final last = _day(index, 6);
    final month = firstOfMonth(last.isAfter(_end) ? _end : last);
    if (month == _month) return;
    _month = month;
    _controller.showMonth(month);
  }

  void _onControllerChanged() {
    if (_controller.month != _month) {
      _month = _controller.month;
      _scroll.jumpTo(_index(_month) * _weekHeight);
    }
    setState(() {});
  }

  bool get _disabledSelection {
    final day = _controller.selectedDay;
    return day != null &&
        (!_controller.canShowMonth(day) ||
            widget.isDayEnabled?.call(day) == false);
  }

  @override
  Widget build(BuildContext context) {
    if (_disabledSelection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _disabledSelection) _controller.clearSelection();
      });
    }
    final today = currentTime();
    return Column(
      children: [
        MonthHeader(
          month: _month,
          onPrevious: _controller.canShowMonth(addMonths(_month, -1))
              ? _controller.previousMonth
              : null,
          onNext: _controller.canShowMonth(addMonths(_month, 1))
              ? _controller.nextMonth
              : null,
          onToday:
              _controller.canShowMonth(today) && _month != firstOfMonth(today)
                  ? () => _controller.showMonth(today)
                  : null,
        ),
        WeekdayLabels(
          firstDayOfWeek: widget.firstDayOfWeek,
          highlightWeekends: widget.highlightWeekends,
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final count = _index(_end) + 1;
            final lastMonthHeight =
                (count - _index(firstOfMonth(_end))) * _weekHeight;
            return ListView.builder(
              key: ObjectKey(_scroll),
              controller: _scroll,
              itemCount: count,
              itemExtent: _weekHeight,
              padding: EdgeInsets.only(
                  bottom: max(0, box.maxHeight - lastMonthHeight)),
              itemBuilder: (context, index) => _week(context, index, today),
            );
          }),
        ),
      ],
    );
  }

  Widget _week(BuildContext context, int index, DateTime today) {
    final days = List.generate(7, (i) => _day(index, i));
    final events = buildGridEvents(widget.events, days).allEventsByDay;
    final first =
        days.indexWhere((day) => day.day == 1 && _controller.canShowMonth(day));
    final theme = Theme.of(context);
    return Column(
      children: [
        SizedBox(
          height: _labelHeight,
          child: first < 0
              ? const Divider()
              : Row(
                  children: [
                    if (first > 0)
                      Expanded(flex: first, child: const Divider(endIndent: 8)),
                    Expanded(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                            MaterialLocalizations.of(context)
                                .formatMonthYear(days[first]),
                            style: theme.textTheme.labelMedium
                                ?.copyWith(color: theme.colorScheme.primary)),
                      ),
                    ),
                    if (first < 6)
                      Expanded(
                          flex: 6 - first, child: const Divider(indent: 8)),
                  ],
                ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final day in days)
                Expanded(
                    child: _controller.canShowMonth(day)
                        ? _cell(day, today, events[day] ?? const [])
                        : const SizedBox.shrink()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(DateTime day, DateTime today, List<MarkdayEvent> events) {
    final enabled = widget.isDayEnabled?.call(day) ?? true;
    return DayCell(
      day: day,
      events: events,
      eventCount: events.length,
      eventCountLabel: widget.eventCountLabel,
      isOutsideMonth: false,
      isToday: isSameDay(day, today),
      isEnabled: enabled,
      isSelected: enabled && isSameDay(day, _controller.selectedDay),
      isWeekend: widget.highlightWeekends && day.weekday >= DateTime.saturday,
      onTap: () {
        _controller.selectVisibleDay(day);
        widget.onDaySelected?.call(day, events);
      },
    );
  }
}
