import '../date_utils.dart';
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
    this.controller,
    this.onDaySelected,
  });

  final List<MarkdayEvent> events;

  /// Defaults to the current month. Ignored when [controller] is provided.
  final DateTime? initialMonth;

  /// Optional controller to read or update the visible month and selected day.
  final MarkdayController? controller;

  /// Called when the user taps a day on the calendar.
  ///
  /// This is not called when [MarkdayController.selectDay] is invoked from
  /// code, preventing feedback loops if a listener updates the controller.
  final void Function(DateTime day, List<MarkdayEvent> events)? onDaySelected;

  @override
  State<MarkdayCalendar> createState() => _MarkdayCalendarState();
}

class _MarkdayCalendarState extends State<MarkdayCalendar> {
  MarkdayController? _internalController;

  MarkdayController get _effectiveController =>
      widget.controller ?? _internalController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = MarkdayController(
        initialMonth: widget.initialMonth,
      );
    }
    _effectiveController.addListener(_handleControllerChanged);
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
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _internalController?.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    setState(() {});
  }

  void _handleDayTap(DateTime day, List<MarkdayEvent> events) {
    _effectiveController.selectDay(day);
    widget.onDaySelected?.call(day, events);
  }

  @override
  Widget build(BuildContext context) {
    final eventsByDay = <DateTime, List<MarkdayEvent>>{};
    for (final event in widget.events) {
      eventsByDay.putIfAbsent(dateOnly(event.date), () => []).add(event);
    }
    List<MarkdayEvent> eventsOn(DateTime day) =>
        eventsByDay[dateOnly(day)] ?? const [];

    final controller = _effectiveController;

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
          onDayTap: (day) => _handleDayTap(day, eventsOn(day)),
        ),
      ],
    );
  }
}
