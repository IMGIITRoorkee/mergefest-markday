import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/scheduler.dart';

import '../date_utils.dart';
import '../day_change.dart';
import '../deadline.dart';
import '../markday_controller.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';
import 'markday_day_events.dart';

/// A scrolling list of upcoming events, grouped under a heading for each day.
///
/// Scrolls by itself using a [ListView], so give it a bounded height (such as
/// inside an [Expanded] or [SizedBox]) when placing it inside a [Column] or
/// another scrolling list.
///
/// Recurring events are expanded from [startDate] (today by default) through
/// [endDate] (90 days from [startDate] by default).
///
/// An event that started before [startDate] but is still going on is listed
/// under [startDate], with its dates in place of its time.
///
/// Give it the same [controller] as a [MarkdayCalendar] to link the two:
/// selecting a day, or the first day of a range, scrolls the agenda to it, or
/// to the next day that has events. Scrolling the agenda shows the month or
/// week of the day at the top without changing the selection.
///
/// The agenda lists only [events]. It doesn't show the events a calendar's
/// `eventLoader` loads, even when the two share a controller.
class MarkdayAgenda extends StatefulWidget {
  const MarkdayAgenda({
    super.key,
    required this.events,
    this.startDate,
    this.endDate,
    this.eventBuilder,
    this.occurrenceBuilder,
    this.onUrlTap,
    this.emptyState = const Text('No upcoming events.'),
    this.padding,
    this.controller,
    this.deadlineLabels = const MarkdayDeadlineLabels(),
    this.now,
  }) : assert(eventBuilder == null || occurrenceBuilder == null);

  final List<MarkdayEvent> events;

  /// First day to include. Defaults to today.
  ///
  /// Selecting an earlier day in a linked calendar scrolls to the top of the
  /// agenda, so pass an earlier date if past days should be listed too.
  final DateTime? startDate;

  /// Last day to include. Defaults to all future single events and 90 days
  /// of recurring events from [startDate].
  ///
  /// Selecting a later day in a linked calendar scrolls to the end.
  final DateTime? endDate;

  /// Replaces the default row for each event; [day] is the date of that
  /// occurrence.
  final Widget Function(BuildContext context, MarkdayEvent event, DateTime day)?
      eventBuilder;

  /// Use instead of [eventBuilder] when a row needs the actual start time
  /// or the original identity of a rescheduled occurrence.
  final Widget Function(BuildContext context, MarkdayOccurrence occurrence)?
      occurrenceBuilder;

  /// Called when the user taps an event with a URL.
  ///
  /// The app decides how to open the URL. Ignored when [eventBuilder] or
  /// [occurrenceBuilder] is set.
  final void Function(Uri url)? onUrlTap;

  /// Shown when there are no upcoming events from [startDate] onward.
  final Widget emptyState;

  /// Padding around the scrolling list.
  final EdgeInsetsGeometry? padding;

  /// Links the agenda to a [MarkdayCalendar] that uses the same controller.
  ///
  /// The agenda never selects a day, so it never calls
  /// [MarkdayCalendar.onDaySelected]. It doesn't show the controller's
  /// `loadedEvents`, only [events], and it does not dispose the controller.
  final MarkdayController? controller;

  /// Text used for deadline rows and countdown badges.
  final MarkdayDeadlineLabels deadlineLabels;

  /// Reference instant for deadline countdowns and closed state. Defaults to
  /// `DateTime.now()`.
  final DateTime? now;

  @override
  State<MarkdayAgenda> createState() => _MarkdayAgendaState();
}

class _MarkdayAgendaState extends State<MarkdayAgenda> with RebuildOnNewDay {
  static const _gap = 16.0;
  static const _scrollDuration = Duration(milliseconds: 300);

  /// Replaced when the agenda goes back to a place, so the list is built there.
  ScrollController _scrollController = ScrollController();

  /// The day rows that are built right now, so the agenda can find the one at
  /// the top and scroll to one without guessing heights.
  final Map<DateTime, BuildContext> _rows = {};

  final Key _centerKey = UniqueKey();

  /// The day at scroll offset 0. Days before it are built upwards from it,
  /// so jumping to any day only needs a jump to 0, however tall the days in
  /// between are. Null means the first day, as in a plain list.
  DateTime? _anchorDay;

  /// What the agenda lists, and its days in order. See [_updateDays].
  Map<DateTime, List<MarkdayOccurrence>> _grouped = const {};
  List<DateTime> _days = const [];
  EdgeInsets _padding = EdgeInsets.zero;

  /// Set while the agenda scrolls because a day was selected, so that the
  /// scroll doesn't move the calendar through the months in between.
  bool _scrollingToDay = false;

  /// Counts the scrolls to a day, so the steps an earlier scroll left for
  /// later frames do nothing once a newer one has started.
  int _scrollGeneration = 0;

  /// The day the agenda follows, the selected day or the first day of a
  /// range, the last time it looked.
  DateTime? _followedDay;

  /// The day a scroll in progress puts at the top, and how far its top is
  /// from the top of the agenda.
  (DateTime, double)? _scrollTarget;

  /// The same for the place to go back to once there are days again. Set when
  /// the days go away, or when a day is selected while there are none.
  (DateTime, double)? _returnTo;

  static DateTime? _dayToFollow(MarkdayController? controller) =>
      controller?.selectedDay ?? controller?.rangeStart;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _updateDays();
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(covariant MarkdayAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newController = oldWidget.controller != widget.controller;
    if (newController) {
      oldWidget.controller?.removeListener(_handleControllerChanged);
      _anchorDay = null;
      _scrollGeneration++;
      _scrollingToDay = false;
      _returnTo = null;
      _attach(widget.controller);
    }
    // The place on screen belongs to the old controller.
    _updateDays(rememberPlace: !newController);
  }

  /// Without a `startDate` the agenda starts at today, so its days can change
  /// at midnight too, with no new widget.
  @override
  void onNewDay() => _updateDays(rescheduleTimer: false);

  @override
  DateTime? nextRebuildTime(DateTime now) {
    if (widget.now != null || !widget.events.any((e) => e.isDeadline)) {
      return null;
    }
    DateTime? next;
    for (final items in _grouped.values) {
      for (final item in items) {
        if (!item.event.isDeadline) continue;
        final due = item.start;
        if (!due.isAfter(now)) continue;
        if (next == null || due.isBefore(next)) {
          next = due;
        }
      }
    }
    return next;
  }

  /// Works out the days again. This runs before the build, so when they all go
  /// away the rows of the last build are still there to look at.
  void _updateDays({bool rememberPlace = true, bool rescheduleTimer = true}) {
    final start = dateOnly(widget.startDate ?? widget.now ?? currentTime());
    final end = widget.endDate != null ? dateOnly(widget.endDate!) : null;
    final daysBefore = _days;
    _grouped = _groupUpcomingEvents(widget.events, start, end);
    _days = _grouped.keys.toList()..sort();
    if (rescheduleTimer) rescheduleRebuildTimer();

    if (widget.controller == null) return;
    final returnTo = _returnTo;
    if (_days.isEmpty) {
      if (rememberPlace && daysBefore.isNotEmpty) _rememberPlace(daysBefore);
    } else if (returnTo != null) {
      _returnToPlace(returnTo);
    }
  }

  void _attach(MarkdayController? controller) {
    _followedDay = _dayToFollow(controller);
    if (controller == null) return;
    controller.addListener(_handleControllerChanged);
    if (_followedDay != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.controller == controller) _scrollToFollowedDay();
      });
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_handleControllerChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// The controller also notifies when the month changes (including when the
  /// agenda itself changes it) and when loaded events arrive, so only a new
  /// selected day, or a new first day of a range, scrolls the agenda. Picking
  /// the last day of a range leaves it where it is.
  void _handleControllerChanged() {
    final followed = _dayToFollow(widget.controller);
    if (isSameDay(followed, _followedDay) ||
        (followed == null && _followedDay == null)) {
      return;
    }
    _followedDay = followed;
    _returnTo = null;
    if (followed != null) _scrollToFollowedDay();
  }

  void _scrollToFollowedDay() {
    final selected = _dayToFollow(widget.controller);
    if (selected == null || !mounted) return;
    if (_days.isEmpty) {
      _returnTo = (dateOnly(selected), 0);
      return;
    }

    final index = _lowerBound(_days, dateOnly(selected));
    final afterLast = index >= _days.length;
    final target = _days[math.min(index, _days.length - 1)];
    final generation = ++_scrollGeneration;
    _scrollingToDay = true;
    _scrollTarget = (dateOnly(selected), 0);

    final row = _rowBox(target);
    if (row != null && _scrollController.hasClients) {
      // Already built, so its position is known: animate there. Once the
      // last day is built the end of the list is known too.
      //
      // Not with Scrollable.ensureVisible, which would also scroll whatever
      // the agenda sits in, such as a page with the calendar above it.
      final position = _scrollController.position;
      final offset = afterLast
          ? position.maxScrollExtent
          : RenderAbstractViewport.of(row)
              .getOffsetToReveal(row, 0)
              .offset
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      _scrollController
          .animateTo(offset, duration: _scrollDuration, curve: Curves.easeInOut)
          .whenComplete(() => _finishScroll(generation));
      return;
    }

    setState(() => _anchorDay = target == _days.first ? null : target);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    SchedulerBinding.instance.addPostFrameCallback((_) => _fillEnd(generation));
  }

  /// After a jump near the end of the list there may be empty space under the
  /// last day. Scrolls up to fill it, then moves the anchor to the day at the
  /// top so the user can't scroll back into that space.
  void _fillEnd(int generation) {
    if (!mounted || generation != _scrollGeneration) return;
    final viewport = _viewportBox();
    final lastRow = _rowBox(_days.last);
    if (viewport == null || lastRow == null || !_scrollController.hasClients) {
      _finishScroll(generation);
      return;
    }

    final lastBottom =
        _topOf(lastRow, viewport) + lastRow.size.height + _padding.bottom;
    final space = viewport.size.height - lastBottom;
    if (space <= 0.5) {
      _finishScroll(generation);
      return;
    }

    final position = _scrollController.position;
    _scrollController
        .jumpTo(math.max(position.pixels - space, position.minScrollExtent));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _scrollGeneration) return;
      _anchorAtTopRow();
      SchedulerBinding.instance
          .addPostFrameCallback((_) => _finishScroll(generation));
    });
  }

  /// Called when the days go away, before the build that removes their rows.
  void _rememberPlace(List<DateTime> daysBefore) {
    if (_scrollingToDay) {
      _returnTo = _scrollTarget;
    } else {
      final top = _topRow();
      _returnTo = top == null || top.$1 == daysBefore.first ? null : top;
    }
    _anchorDay = null;
    // The steps a scroll left for later frames need the days that went away.
    _scrollGeneration++;
    _scrollingToDay = false;
  }

  /// Called when there are days again, before the build that uses the anchor.
  void _returnToPlace((DateTime, double) place) {
    final (day, y) = place;
    final target = _days[math.min(_lowerBound(_days, day), _days.length - 1)];
    final generation = ++_scrollGeneration;
    _returnTo = null;
    _scrollTarget = place;
    _scrollingToDay = true;
    _anchorDay = target == _days.first ? null : target;

    final oldScrollController = _scrollController;
    _scrollController = ScrollController(
      initialScrollOffset: target == day && _anchorDay != null ? -y : 0,
      // An offset saved in a PageStorage would be used instead of this one.
      keepScrollOffset: false,
    )..addListener(_handleScroll);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // Only now has a list that was still on screen let go of it.
      oldScrollController.dispose();
      _fillEnd(generation);
    });
  }

  void _anchorAtTopRow() {
    final top = _topRow();
    if (top == null || !_scrollController.hasClients) return;
    final (day, y) = top;
    final isFirst = day == _days.first;
    setState(() => _anchorDay = isFirst ? null : day);
    _scrollController.jumpTo((isFirst ? _padding.top : 0) - y);
  }

  void _finishScroll(int generation) {
    if (generation == _scrollGeneration) _scrollingToDay = false;
  }

  bool _monthUpdateScheduled = false;

  /// Runs before the list is laid out at its new position, so the day at the
  /// top is looked up after the frame.
  void _handleScroll() {
    if (widget.controller == null || _scrollingToDay) return;
    if (_monthUpdateScheduled) return;
    _monthUpdateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _monthUpdateScheduled = false;
      final controller = widget.controller;
      if (!mounted || controller == null || _scrollingToDay) return;
      final top = _topRow();
      if (top == null) return;
      if (controller.weekStart == null) {
        controller.showMonth(top.$1);
      } else {
        controller.showDay(top.$1);
      }
    });
  }

  RenderBox? _viewportBox() {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  RenderBox? _rowBox(DateTime day) {
    final row = _rows[day];
    if (row == null || !row.mounted) return null;
    final box = row.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  double _topOf(RenderBox row, RenderBox viewport) =>
      row.localToGlobal(Offset.zero, ancestor: viewport).dy;

  /// The built day that covers the top of the agenda, and where its top is.
  (DateTime, double)? _topRow() {
    final viewport = _viewportBox();
    if (viewport == null) return null;

    (DateTime, double)? covering;
    (DateTime, double)? highest;
    for (final day in _rows.keys) {
      final box = _rowBox(day);
      if (box == null) continue;
      final y = _topOf(box, viewport);
      // Days before the anchor stay just above the top, however far the agenda
      // is scrolled past them. The gap under a day still belongs to it.
      if (y + box.size.height + _gap <= 0.5) continue;
      if (y <= 0.5 && (covering == null || y > covering.$2)) {
        covering = (day, y);
      }
      if (highest == null || y < highest.$2) highest = (day, y);
    }
    return covering ?? highest;
  }

  Widget _dayEvents(
    DateTime day,
    Map<DateTime, List<MarkdayOccurrence>> grouped,
    DateTime referenceNow,
  ) {
    final eventBuilder = widget.eventBuilder;
    return DayOccurrenceList(
      day: day,
      occurrences: grouped[day]!,
      deadlineLabels: widget.deadlineLabels,
      showDeadlineCountdown: true,
      now: referenceNow,
      itemBuilder: eventBuilder == null
          ? widget.occurrenceBuilder
          : (context, item) => eventBuilder(context, item.event, day),
      onUrlTap: widget.onUrlTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final referenceNow = widget.now ?? currentTime();
    final grouped = _grouped;
    if (grouped.isEmpty) return Center(child: widget.emptyState);

    if (widget.controller == null) {
      return ListView.separated(
        padding: widget.padding,
        itemCount: _days.length,
        separatorBuilder: (_, __) => const SizedBox(height: _gap),
        itemBuilder: (context, index) =>
            _dayEvents(_days[index], grouped, referenceNow),
      );
    }

    _padding =
        (widget.padding ?? EdgeInsets.zero).resolve(Directionality.of(context));
    final days = _days;
    final anchorDay = _anchorDay;
    final anchor = anchorDay == null
        ? 0
        : math.min(_lowerBound(days, anchorDay), days.length - 1);

    Widget row(int index) {
      final day = days[index];
      return Padding(
        key: ValueKey(day),
        padding: EdgeInsets.only(bottom: index < days.length - 1 ? _gap : 0),
        child: _DayRow(
          day: day,
          rows: _rows,
          child: _dayEvents(day, grouped, referenceNow),
        ),
      );
    }

    return CustomScrollView(
      // A new scroll controller only sets the offset of a new list.
      key: ObjectKey(_scrollController),
      controller: _scrollController,
      center: _centerKey,
      slivers: [
        // Built upwards from the anchor, so the top padding ends up on top.
        SliverPadding(
          padding: anchor == 0
              ? EdgeInsets.zero
              : EdgeInsets.fromLTRB(
                  _padding.left, _padding.top, _padding.right, 0),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => row(anchor - 1 - index),
              childCount: anchor,
            ),
          ),
        ),
        SliverPadding(
          key: _centerKey,
          padding: EdgeInsets.fromLTRB(
            _padding.left,
            anchor == 0 ? _padding.top : 0,
            _padding.right,
            _padding.bottom,
          ),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => row(anchor + index),
              childCount: days.length - anchor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Registers its context under [day] while it's built.
class _DayRow extends StatefulWidget {
  const _DayRow({required this.day, required this.rows, required this.child});

  final DateTime day;
  final Map<DateTime, BuildContext> rows;
  final Widget child;

  @override
  State<_DayRow> createState() => _DayRowState();
}

class _DayRowState extends State<_DayRow> {
  @override
  void initState() {
    super.initState();
    widget.rows[widget.day] = context;
  }

  @override
  void didUpdateWidget(covariant _DayRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day || oldWidget.rows != widget.rows) {
      _unregister(oldWidget);
      widget.rows[widget.day] = context;
    }
  }

  @override
  void dispose() {
    _unregister(widget);
    super.dispose();
  }

  /// Another row for the same day may have registered since.
  void _unregister(_DayRow row) {
    if (row.rows[row.day] == context) row.rows.remove(row.day);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The index of the first of [days] (sorted) that is on or after [day], or
/// `days.length` if there is none.
int _lowerBound(List<DateTime> days, DateTime day) {
  var low = 0;
  var high = days.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (days[mid].isBefore(day)) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

Map<DateTime, List<MarkdayOccurrence>> _groupUpcomingEvents(
  List<MarkdayEvent> events,
  DateTime start,
  DateTime? end,
) {
  if (end != null && end.isBefore(start)) return const {};

  final recurringEnd = end ?? DateTime(start.year, start.month, start.day + 90);
  final grouped = <DateTime, List<MarkdayOccurrence>>{};

  for (final event in events) {
    final last = event.recurrence == null ? end ?? event.date : recurringEnd;
    // Keep the latest ongoing repeat unless a session starts on the first
    // day. Separate sessions moved onto that day each get their own row.
    MarkdayOccurrence? ongoing;
    for (final item in overlappingOccurrences(event, start, last)) {
      final day = dateOnly(item.start);
      if (day.isBefore(start)) {
        ongoing = item;
        continue;
      }
      if (day == start) ongoing = null;
      grouped.putIfAbsent(day, () => []).add(item);
    }
    if (ongoing != null) {
      grouped.putIfAbsent(start, () => []).add(ongoing);
    }
  }
  return grouped;
}
