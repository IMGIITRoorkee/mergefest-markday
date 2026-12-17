import '../date_utils.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';
import 'month_grid.dart';
import 'month_header.dart';

/// A month calendar that puts a dot under each day that has events.
class MarkdayCalendar extends StatefulWidget {
  const MarkdayCalendar({
    super.key,
    this.events = const [],
    this.initialMonth,
    this.controller,
    this.onDaySelected,
    this.isDayEnabled,
    this.highlightWeekends = true,
    this.firstDayOfWeek = DateTime.monday,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  final DateTime? initialMonth;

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

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  MarkdayController? _internalController;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  bool _isEnabled(DateTime day) => widget.isDayEnabled?.call(day) ?? true;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController =
          MarkdayController(initialMonth: widget.initialMonth);
    }
    _effectiveController.addListener(_handleControllerChanged);
    _scheduleClearDisabledSelection();
  }

  @override
  void didUpdateWidget(covariant MarkdayCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);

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
    _internalController?.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {});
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
    final days = monthGridDays(
      controller.month,
      firstDayOfWeek: widget.firstDayOfWeek,
    );
    final eventsByDay = <DateTime, List<MarkdayEvent>>{};
    for (final event in widget.events) {
      for (final date in occurrencesBetween(event, days.first, days.last)) {
        eventsByDay.putIfAbsent(dateOnly(date), () => []).add(event);
      }
    }
    List<MarkdayEvent> eventsOn(DateTime day) =>
        eventsByDay[dateOnly(day)] ?? const [];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MonthHeader(
          month: controller.month,
          onPrevious: controller.previousMonth,
          onNext: controller.nextMonth,
        ),
        MonthGrid(
          month: controller.month,
          today: DateTime.now(),
          selectedDay: controller.selectedDay,
          eventsOn: eventsOn,
          isDayEnabled: _isEnabled,
          onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
          highlightWeekends: widget.highlightWeekends,
          firstDayOfWeek: widget.firstDayOfWeek,
        ),
      ],
    );
  }
}
