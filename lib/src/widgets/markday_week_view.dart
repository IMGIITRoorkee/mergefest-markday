import 'dart:async';
import 'dart:math';

import '../date_utils.dart';
import '../deadline.dart';
import '../markday_event.dart';
import '../material.dart';
import '../week_layout.dart';
import 'all_day_strip.dart';
import 'week_blocks.dart';

/// A week with the days across the top and the hours down the side. Each event
/// is a block at its time, and events that overlap sit side by side.
///
/// Scrolls through the day by itself, so give it a bounded height, such as
/// inside an [Expanded] or [SizedBox]. Where the height is unbounded, as in a
/// [ListView], it is [defaultHeight] pixels tall.
///
/// It opens about an hour before now if today is in the week, and at 8 in the
/// morning if not. The "Today" button in the header goes back to this week and
/// to that time, from any week. Weeks start on [firstDayOfWeek], Monday by default, like in
/// [MarkdayCalendar].
///
/// An event without a [MarkdayEvent.end], or with one that isn't after its
/// start, is shown as a 15-minute block. Shorter events are drawn that tall
/// too.
///
/// Events that last 24 hours or more are bars in a strip above the hours, as
/// [showsInAllDayStrip] explains, so they don't take a column all day. The
/// strip shows up to four lines, or two when the view is narrower than 600
/// pixels, as on a phone. If there are more, the last line has a "+N" under
/// each day, which calls [onMoreTap].
class MarkdayWeekView extends StatefulWidget {
  const MarkdayWeekView({
    super.key,
    this.events = const [],
    this.initialWeek,
    this.hourHeight = 48,
    this.onEventTap,
    this.onMoreTap,
    this.firstDayOfWeek = DateTime.monday,
    this.deadlineLabels = const MarkdayDeadlineLabels(),
    this.allDayLabel = 'All day',
  })  : assert(hourHeight > 0, 'hourHeight must be more than 0'),
        assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  /// The height when the parent doesn't limit it.
  static const double defaultHeight = 480;

  final List<MarkdayEvent> events;

  /// Any date in the week to show first. Defaults to the current week.
  final DateTime? initialWeek;

  /// How tall an hour is, in logical pixels.
  final double hourHeight;

  /// Called with the tapped event, as the object in [events], and the start of
  /// the occurrence that was tapped, for a block in the hours or a bar in the
  /// strip above them.
  ///
  /// For an event that doesn't repeat, that's [MarkdayEvent.date]. An event
  /// that goes over midnight has the same start on all its days.
  final void Function(MarkdayEvent event, DateTime start)? onEventTap;

  /// Called when a "+N" is tapped, in the hours or in the strip, which stands
  /// for events there was no room for. Gets the day and all of its events, in
  /// the hours and in the strip, as the objects in [events], like
  /// [MarkdayCalendar.onDaySelected] does.
  final void Function(DateTime day, List<MarkdayEvent> events)? onMoreTap;

  /// The day each week starts on, from [DateTime.monday] to
  /// [DateTime.sunday]. Defaults to Monday.
  final int firstDayOfWeek;

  /// Text used for deadline screen-reader labels.
  final MarkdayDeadlineLabels deadlineLabels;
  final String allDayLabel;

  @override
  State<MarkdayWeekView> createState() => _MarkdayWeekViewState();
}

class _MarkdayWeekViewState extends State<MarkdayWeekView> {
  static const double _hoursWidth = 40;

  /// Narrower than this, the view is on a phone, and the strip above the hours
  /// shows fewer lines.
  static const double _phoneWidth = 600;
  static const int _stripLines = 4;
  static const int _phoneStripLines = 2;

  /// The first day shown.
  late DateTime _weekStart;
  late final Timer _clock;

  // Made with the first layout, as where to start depends on the height.
  ScrollController? _scroll;

  @override
  void initState() {
    super.initState();
    _weekStart = _startOfWeek(widget.initialWeek ?? DateTime.now());
    // Moves the line that shows the time, and today's mark at midnight.
    _clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void didUpdateWidget(MarkdayWeekView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.firstDayOfWeek != oldWidget.firstDayOfWeek) {
      // Keeps today in view if it was, and otherwise the first day shown.
      final now = DateTime.now();
      final days = [for (var i = 0; i < 7; i++) _day(i)];
      final today = days.any((day) => isSameDay(day, now));
      _weekStart = _startOfWeek(today ? now : _weekStart);
    }
  }

  /// The first day of the week that [date] is in.
  DateTime _startOfWeek(DateTime date) => DateTime(
        date.year,
        date.month,
        date.day - (date.weekday - widget.firstDayOfWeek) % 7,
      );

  @override
  void dispose() {
    _clock.cancel();
    _scroll?.dispose();
    super.dispose();
  }

  // Built from the date rather than by adding a Duration, which is off by an
  // hour around daylight saving.
  DateTime _day(int offset) =>
      DateTime(_weekStart.year, _weekStart.month, _weekStart.day + offset);

  void _moveWeeks(int weeks) => setState(() => _weekStart = _day(7 * weeks));

  double _top(Duration time) =>
      time.inMicroseconds / Duration.microsecondsPerHour * widget.hourHeight;

  ScrollController _scrollFor(double viewHeight, int today, DateTime now) {
    final existing = _scroll;
    if (existing != null) return existing;
    final start = today < 0 ? const Duration(hours: 8) : _nowStart(now);
    final lowest = max(0.0, 24 * widget.hourHeight - viewHeight);
    return _scroll = ScrollController(
      initialScrollOffset: _top(start).clamp(0.0, lowest),
    );
  }

  /// Where the hours start in today's week: an hour before [now].
  Duration _nowStart(DateTime now) => timeOfDay(now) - const Duration(hours: 1);

  /// Shows the week with today in it, and scrolls to about an hour before
  /// now, as when the view opens in this week.
  void _goToToday() {
    final now = DateTime.now();
    setState(() => _weekStart = _startOfWeek(now));
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    scroll.jumpTo(
      _top(_nowStart(now)).clamp(0.0, scroll.position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 0; i < 7; i++) _day(i)];
    final today = days.indexWhere((day) => isSameDay(day, now));
    final segments = weekSegments(
      [
        for (final event in widget.events)
          if (!showsInAllDayStrip(event)) event,
      ],
      _weekStart,
    );
    final strip = allDayStripLayout(
      [
        for (final event in widget.events)
          if (showsInAllDayStrip(event)) event,
      ],
      _weekStart,
    );

    // All the events on a day, in the hours and in the strip, in the order
    // the app gave them.
    List<MarkdayEvent> eventsOn(int day) {
      final onDay = {
        for (final segment in strip.segments)
          if (segment.startCol <= day && day <= segment.endCol) segment.event,
        for (final segment in segments[day]) segment.event,
      };
      return {
        for (final event in widget.events)
          if (onDay.contains(event)) event,
      }.toList();
    }

    final onEventTap = widget.onEventTap;
    final onMoreTap = widget.onMoreTap;

    final view = Column(
      children: [
        _WeekHeader(
          first: days.first,
          last: days.last,
          onPrevious: () => _moveWeeks(-1),
          onNext: () => _moveWeeks(1),
          onToday: _goToToday,
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: _hoursWidth),
          child: Row(
            children: [
              for (final (i, day) in days.indexed)
                Expanded(child: _DayLabel(day: day, isToday: i == today)),
            ],
          ),
        ),
        if (strip.lineCount > 0)
          LayoutBuilder(
            builder: (context, constraints) {
              final lines = constraints.maxWidth < _phoneWidth
                  ? _phoneStripLines
                  : _stripLines;
              return Padding(
                padding: const EdgeInsetsDirectional.only(start: _hoursWidth),
                child: SizedBox(
                  height: AllDayStrip.height(context, strip, lines),
                  child: AllDayStrip(
                    layout: strip,
                    maxLines: lines,
                    allDayLabel: widget.allDayLabel,
                    onBarTap: onEventTap == null
                        ? null
                        : (segment) => onEventTap(
                              segment.event,
                              segment.occurrenceStart,
                            ),
                    onMoreTap: onMoreTap == null
                        ? null
                        : (day) => onMoreTap(days[day], eventsOn(day)),
                  ),
                ),
              );
            },
          ),
        const Divider(height: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              controller: _scrollFor(constraints.maxHeight, today, now),
              child: SizedBox(
                height: 24 * widget.hourHeight,
                child: _buildHours(
                  context,
                  dayWidth: max(0, constraints.maxWidth - _hoursWidth) / 7,
                  days: days,
                  segments: segments,
                  eventsOn: eventsOn,
                  today: today,
                  now: now,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? view
          : SizedBox(height: MarkdayWeekView.defaultHeight, child: view),
    );
  }

  Widget _buildHours(
    BuildContext context, {
    required double dayWidth,
    required List<DateTime> days,
    required List<List<WeekSegment>> segments,
    required List<MarkdayEvent> Function(int day) eventsOn,
    required int today,
    required DateTime now,
  }) {
    final lineColor = Theme.of(context).colorScheme.outlineVariant;

    return Stack(
      children: [
        for (var hour = 1; hour < 24; hour++) ...[
          PositionedDirectional(
            start: _hoursWidth,
            end: 0,
            top: hour * widget.hourHeight,
            height: 1,
            child: ColoredBox(color: lineColor),
          ),
          // Centred on its line.
          PositionedDirectional(
            start: 0,
            width: _hoursWidth,
            top: (hour - 0.5) * widget.hourHeight,
            height: widget.hourHeight,
            // Events say their own times to a screen reader.
            child: ExcludeSemantics(child: _HourLabel(hour: hour)),
          ),
        ],
        for (var day = 0; day < 7; day++)
          PositionedDirectional(
            start: _hoursWidth + day * dayWidth,
            top: 0,
            bottom: 0,
            width: 1,
            child: ColoredBox(color: lineColor),
          ),
        for (var day = 0; day < 7; day++)
          ..._buildDay(
            days[day],
            segments[day],
            () => eventsOn(day),
            day * dayWidth,
            dayWidth,
          ),
        if (today >= 0)
          PositionedDirectional(
            start: _hoursWidth + today * dayWidth,
            width: dayWidth,
            top: _top(timeOfDay(now)) - NowLine.height / 2,
            height: NowLine.height,
            child: const IgnorePointer(child: NowLine()),
          ),
      ],
    );
  }

  List<Widget> _buildDay(
    DateTime day,
    List<WeekSegment> segments,
    List<MarkdayEvent> Function() eventsOn,
    double dayStart,
    double dayWidth,
  ) {
    final layout = layoutDay(segments, dayWidth);
    final onEventTap = widget.onEventTap;
    final onMoreTap = widget.onMoreTap;

    // Leaves a pixel free on two sides, so that blocks don't run together.
    Widget place(double left, double width, Duration start, Duration end,
            Widget block) =>
        PositionedDirectional(
          start: _hoursWidth + dayStart + left,
          width: width,
          top: _top(start),
          height: _top(end) - _top(start),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 1, top: 1),
            child: block,
          ),
        );

    return [
      for (final WeekBlock(:segment, :left, :width) in layout.blocks)
        place(
          left,
          width,
          segment.start,
          segment.end,
          WeekEventBlock(
            segment: segment,
            deadlineLabels: widget.deadlineLabels,
            onTap: onEventTap == null
                ? null
                : () => onEventTap(segment.event, segment.occurrenceStart),
          ),
        ),
      for (final more in layout.more)
        place(
          more.left,
          more.width,
          more.start,
          more.end,
          WeekMoreBlock(
            more: more,
            deadlineLabels: widget.deadlineLabels,
            onTap: onMoreTap == null
                ? null
                // A set, as a repeating event can be on one day twice.
                : () => onMoreTap(day, eventsOn()),
          ),
        ),
    ];
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.first,
    required this.last,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final DateTime first;
  final DateTime last;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          // Flutter has no "Previous week", and this one is translated.
          tooltip: localizations.previousPageTooltip,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Text(
            '${localizations.formatShortMonthDay(first)} – '
            '${localizations.formatShortDate(last)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        // The same button as in the month calendar's header.
        IconButton(
          key: const Key('today_button'),
          icon: const Icon(Icons.today),
          tooltip: localizations.currentDateLabel,
          onPressed: onToday,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: localizations.nextPageTooltip,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day, required this.isToday});

  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      label: localizations.formatFullDate(day),
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            localizations.narrowWeekdays[day.weekday % 7],
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: isToday ? Border.all(color: colors.primary) : null,
            ),
            child: Text(localizations.formatDecimal(day.day)),
          ),
        ],
      ),
    );
  }
}

class _HourLabel extends StatelessWidget {
  const _HourLabel({required this.hour});

  final int hour;

  /// "10 AM", or "10:00" with a 24-hour clock. "10:00 AM" would be too wide.
  String _text(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final use24Hours = MediaQuery.alwaysUse24HourFormatOf(context);
    final time = TimeOfDay(hour: hour, minute: 0);
    final format =
        localizations.timeOfDayFormat(alwaysUse24HourFormat: use24Hours);
    if (hourFormat(of: format) != HourFormat.h) {
      return localizations.formatTimeOfDay(
        time,
        alwaysUse24HourFormat: use24Hours,
      );
    }
    final number = localizations.formatHour(time);
    final period = time.period == DayPeriod.am
        ? localizations.anteMeridiemAbbreviation
        : localizations.postMeridiemAbbreviation;
    return format == TimeOfDayFormat.a_space_h_colon_mm
        ? '$period $number'
        : '$number $period';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _text(context),
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
