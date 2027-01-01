// ignore_for_file: deprecated_member_use
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../date_utils.dart';
import '../day_change.dart';
import '../markday_event.dart';
import '../material.dart';
import '../timeline_layout.dart';

/// Displays [events] on a horizontal date axis with one row per event group.
class MarkdayTimeline extends StatefulWidget {
  const MarkdayTimeline({
    super.key,
    required this.events,
    this.today,
    this.firstDay,
    this.lastDay,
    this.groupOrder,
    this.ungroupedLabel = 'Other',
    this.onEventTap,
    this.initialVisibleDays,
    this.minVisibleDays = 7,
    this.maxVisibleDays = 180,
    this.groupColumnWidth = 112.0,
    this.headerHeight = 48.0,
    this.laneHeight = 28.0,
    this.rowVerticalPadding = 12.0,
  });

  final List<MarkdayEvent> events;
  final DateTime? today;
  final DateTime? firstDay;
  final DateTime? lastDay;
  final List<String>? groupOrder;
  final String ungroupedLabel;
  final void Function(MarkdayEvent event, DateTime day)? onEventTap;
  final int? initialVisibleDays;
  final int minVisibleDays;
  final int maxVisibleDays;
  final double groupColumnWidth;
  final double headerHeight;
  final double laneHeight;
  final double rowVerticalPadding;

  @override
  State<MarkdayTimeline> createState() => _MarkdayTimelineState();
}

class _MarkdayTimelineState extends State<MarkdayTimeline>
    with RebuildOnNewDay {
  late final ScrollController _horizontalController;
  late final ScrollController _verticalController;

  late DateTime _today;
  late DateTime _firstDay;
  late DateTime _lastDay;
  late int _totalDays;

  double? _dayWidth;
  double? _pinchBaseDayWidth;
  double? _pinchInitialSpan;
  double? _pendingScrollOffset;
  double? _lastPinchTargetOffset;
  bool _ignoreScrollFromPinch = false;
  bool _didInitialScroll = false;
  final Map<int, Offset> _pointerPositions = <int, Offset>{};

  List<TimelineGroupRow> _rows = const [];
  double? _cachedLayoutDayWidth;

  @override
  void initState() {
    super.initState();
    _horizontalController = ScrollController()..addListener(_onScrollChanged);
    _verticalController = ScrollController()..addListener(_onScrollChanged);
    _recomputeRange();
  }

  @override
  void didUpdateWidget(MarkdayTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events ||
        oldWidget.today != widget.today ||
        oldWidget.firstDay != widget.firstDay ||
        oldWidget.lastDay != widget.lastDay ||
        oldWidget.groupOrder != widget.groupOrder) {
      _recomputeRange();
      _cachedLayoutDayWidth = null;
    }
  }

  @override
  void dispose() {
    _horizontalController
      ..removeListener(_onScrollChanged)
      ..dispose();
    _verticalController
      ..removeListener(_onScrollChanged)
      ..dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    final holdOffset = _pendingScrollOffset ??
        (_ignoreScrollFromPinch ? _lastPinchTargetOffset : null);
    if (holdOffset != null && _horizontalController.hasClients) {
      final target = holdOffset.clamp(
        0.0,
        _horizontalController.position.maxScrollExtent,
      );
      if ((_horizontalController.offset - target).abs() > 0.5) {
        _horizontalController.jumpTo(target);
        return;
      }
    }
    if (mounted) setState(() {});
  }

  /// Only today moves on. The range stays, as a new first day would shift
  /// everything on screen by a day.
  @override
  void onNewDay() {
    if (widget.today != null) return;
    _today = dateOnly(currentTime());
    _cachedLayoutDayWidth = null;
  }

  void _recomputeRange() {
    _today = dateOnly(widget.today ?? currentTime());
    var minDay = widget.firstDay != null
        ? dateOnly(widget.firstDay!)
        : DateTime(_today.year, _today.month - 3, _today.day);
    var maxDay = widget.lastDay != null
        ? dateOnly(widget.lastDay!)
        : DateTime(_today.year, _today.month + 6, _today.day);

    for (final event in widget.events) {
      final start = dateOnly(event.date);
      if (widget.firstDay == null && start.isBefore(minDay)) {
        minDay = DateTime(start.year, start.month, start.day - 7);
      }
      final until = event.recurrence?.until;
      if (widget.lastDay == null) {
        if (until != null && dateOnly(until).isAfter(maxDay)) {
          maxDay = DateTime(until.year, until.month, until.day + 7);
        } else if (start.isAfter(maxDay)) {
          maxDay = DateTime(start.year, start.month, start.day + 14);
        }
      }
    }

    if (maxDay.isBefore(minDay)) maxDay = minDay;
    _firstDay = minDay;
    _lastDay = maxDay;
    _totalDays = dayNumber(_lastDay) - dayNumber(_firstDay) + 1;
  }

  void _ensureLayout(double dayWidth) {
    if (_cachedLayoutDayWidth == dayWidth && _rows.isNotEmpty) return;
    _cachedLayoutDayWidth = dayWidth;

    final groups = orderTimelineGroups(
      widget.events,
      today: _today,
      horizon: _lastDay,
      groupOrder: widget.groupOrder,
    );

    _rows = [
      for (final group in groups)
        layoutGroupOccurrences(
          group: group,
          events: widget.events,
          firstDay: _firstDay,
          lastDay: _lastDay,
          dayWidth: dayWidth,
        ),
    ];
  }

  double _rowHeight(TimelineGroupRow row) =>
      row.laneCount * widget.laneHeight + widget.rowVerticalPadding;

  (double minW, double maxW) _dayWidthBounds(double gridWidth) {
    final safeWidth = max(120.0, gridWidth);
    final minW = max(1.5, safeWidth / widget.maxVisibleDays);
    final maxW = max(64.0, safeWidth / widget.minVisibleDays);
    return (minW, maxW);
  }

  int _defaultVisibleDays(double gridWidth) {
    if (widget.initialVisibleDays != null) return widget.initialVisibleDays!;
    return (gridWidth / 44.0)
        .floor()
        .clamp(widget.minVisibleDays, min(28, widget.maxVisibleDays));
  }

  void _applyZoom({
    required double targetDayWidth,
    required double localFocalX,
    required double gridWidth,
    required bool isRtl,
  }) {
    final currentW = _dayWidth;
    if (currentW == null) return;
    final (minW, maxW) = _dayWidthBounds(gridWidth);
    final nextW = targetDayWidth.clamp(minW, maxW);
    if ((nextW - currentW).abs() < 0.01) return;

    final maxExtent = max(0.0, _totalDays * nextW - gridWidth);
    final currentOffset = _pendingScrollOffset ??
        (_horizontalController.hasClients ? _horizontalController.offset : 0.0);
    final nextOffset = zoomScrollOffset(
      currentScrollOffset: currentOffset,
      localFocalX: localFocalX,
      viewportWidth: gridWidth,
      oldDayWidth: currentW,
      newDayWidth: nextW,
      maxScrollExtent: maxExtent,
      isRtl: isRtl,
    );

    setState(() {
      _dayWidth = nextW;
      _pendingScrollOffset = nextOffset;
      _lastPinchTargetOffset = nextOffset;
      _ensureLayout(nextW);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _pendingScrollOffset;
      _pendingScrollOffset = null;
      if (target != null && _horizontalController.hasClients) {
        _horizontalController.jumpTo(
          target.clamp(0.0, _horizontalController.position.maxScrollExtent),
        );
      }
    });
  }

  void _zoomToMergedBar(TimelineBar bar, double gridWidth, bool isRtl) {
    final currentW = _dayWidth;
    if (currentW == null) return;
    final (minW, maxW) = _dayWidthBounds(gridWidth);
    final nextW = targetDayWidthForMergedBar(
      currentDayWidth: currentW,
      minDayWidth: minW,
      maxDayWidth: maxW,
    );
    if ((nextW - currentW).abs() < 0.01) {
      widget.onEventTap?.call(bar.event, bar.day);
      return;
    }

    final pillCenterDay = bar.startDayOffset + (bar.daySpan / 2.0);
    final maxExtent = max(0.0, _totalDays * nextW - gridWidth);
    final targetOffset =
        ((pillCenterDay * nextW) - (gridWidth / 2.0)).clamp(0.0, maxExtent);

    setState(() {
      _dayWidth = nextW;
      _pendingScrollOffset = targetOffset;
      _lastPinchTargetOffset = targetOffset;
      _ensureLayout(nextW);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _pendingScrollOffset;
      _pendingScrollOffset = null;
      if (target != null && _horizontalController.hasClients) {
        _horizontalController.jumpTo(
          target.clamp(0.0, _horizontalController.position.maxScrollExtent),
        );
      }
    });
  }

  void _handlePointerSignal(
    PointerSignalEvent event,
    double gridWidth,
    bool isRtl,
  ) {
    if (event is! PointerScrollEvent) return;
    final keys = HardwareKeyboard.instance;
    if (!(keys.isControlPressed || keys.isMetaPressed) || _dayWidth == null) {
      return;
    }

    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      final scroll = signal as PointerScrollEvent;
      final factor = scroll.scrollDelta.dy < 0 ? 1.15 : (1 / 1.15);
      final localX = (scroll.localPosition.dx - widget.groupColumnWidth)
          .clamp(0.0, gridWidth);
      _applyZoom(
        targetDayWidth: _dayWidth! * factor,
        localFocalX: localX,
        gridWidth: gridWidth,
        isRtl: isRtl,
      );
    });
  }

  void _onPointerDown(PointerDownEvent event) {
    final wasPinching = _pointerPositions.length >= 2;
    _pointerPositions[event.pointer] = event.localPosition;
    if (_pointerPositions.length >= 2) {
      _ignoreScrollFromPinch = true;
      final pts = _pointerPositions.values.take(2).toList();
      _pinchInitialSpan = max(10.0, (pts[0] - pts[1]).distance);
      _pinchBaseDayWidth = _dayWidth;
    }
    if (wasPinching != (_pointerPositions.length >= 2) && mounted) {
      setState(() {});
    }
  }

  void _onPointerMove(
    PointerMoveEvent event,
    double leadingWidth,
    double gridWidth,
    bool isRtl,
  ) {
    if (!_pointerPositions.containsKey(event.pointer)) return;
    _pointerPositions[event.pointer] = event.localPosition;
    if (_pointerPositions.length >= 2 &&
        _pinchInitialSpan != null &&
        _pinchBaseDayWidth != null) {
      final pts = _pointerPositions.values.take(2).toList();
      final span = max(10.0, (pts[0] - pts[1]).distance);
      final scale = span / _pinchInitialSpan!;
      final focalDx = (pts[0].dx + pts[1].dx) / 2;
      final localX = (focalDx - leadingWidth).clamp(0.0, gridWidth);
      _applyZoom(
        targetDayWidth: _pinchBaseDayWidth! * scale,
        localFocalX: localX,
        gridWidth: gridWidth,
        isRtl: isRtl,
      );
    }
  }

  void _onPointerUpOrCancel(int pointer) {
    final wasPinching = _pointerPositions.length >= 2;
    _pointerPositions.remove(pointer);
    if (_pointerPositions.length < 2) {
      _pinchInitialSpan = null;
      _pinchBaseDayWidth = null;
    }
    if (_pointerPositions.isEmpty) {
      _ignoreScrollFromPinch = false;
    }
    if (wasPinching != (_pointerPositions.length >= 2) && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final leadingWidth = min(widget.groupColumnWidth, totalWidth * 0.36);
        final gridWidth = max(120.0, totalWidth - leadingWidth);

        final (minW, maxW) = _dayWidthBounds(gridWidth);
        _dayWidth = (_dayWidth ?? (gridWidth / _defaultVisibleDays(gridWidth)))
            .clamp(minW, maxW);
        final dayWidth = _dayWidth!;
        _ensureLayout(dayWidth);

        final todayOffset = dayNumber(_today) - dayNumber(_firstDay);
        if (!_didInitialScroll &&
            todayOffset >= 0 &&
            todayOffset < _totalDays) {
          _didInitialScroll = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_horizontalController.hasClients) return;
            final target = (todayOffset * dayWidth - gridWidth * 0.25)
                .clamp(0.0, _horizontalController.position.maxScrollExtent);
            _horizontalController.jumpTo(target);
          });
        }

        final horizontalOffset = _pendingScrollOffset ??
            (_horizontalController.hasClients
                ? _horizontalController.offset
                : 0.0);
        final verticalOffset =
            _verticalController.hasClients ? _verticalController.offset : 0.0;

        final (firstVisDay, lastVisDay) = visibleDayRange(
          scrollOffset: horizontalOffset,
          viewportWidth: gridWidth,
          dayWidth: dayWidth,
          totalDays: _totalDays,
        );

        final trackWidth = _totalDays * dayWidth;
        final totalRowsHeight =
            _rows.fold<double>(0.0, (sum, r) => sum + _rowHeight(r));
        final dividerColor = theme.dividerColor;
        final isPinching = _pointerPositions.length >= 2;

        return Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: (e) =>
              _onPointerMove(e, leadingWidth, gridWidth, isRtl),
          onPointerUp: (e) => _onPointerUpOrCancel(e.pointer),
          onPointerCancel: (e) => _onPointerUpOrCancel(e.pointer),
          onPointerSignal: (e) => _handlePointerSignal(e, gridWidth, isRtl),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border.all(color: dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: [
                  SizedBox(
                    height: widget.headerHeight,
                    child: Row(
                      children: [
                        Container(
                          width: leadingWidth,
                          height: widget.headerHeight,
                          alignment: AlignmentDirectional.centerStart,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            border: Border(
                              bottom: BorderSide(color: dividerColor),
                              right: isRtl
                                  ? BorderSide.none
                                  : BorderSide(color: dividerColor),
                              left: isRtl
                                  ? BorderSide(color: dividerColor)
                                  : BorderSide.none,
                            ),
                          ),
                          child: Text(
                            'Group',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRect(
                            child: _buildDateHeader(
                              context: context,
                              horizontalOffset: horizontalOffset,
                              trackWidth: trackWidth,
                              dayWidth: dayWidth,
                              firstVisDay: firstVisDay,
                              lastVisDay: lastVisDay,
                              todayOffset: todayOffset,
                              isRtl: isRtl,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _rows.isEmpty
                        ? Center(
                            child: Text(
                              'No events to display',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: leadingWidth,
                                child: ClipRect(
                                  child: _buildGroupColumn(
                                    context: context,
                                    verticalOffset: verticalOffset,
                                    isRtl: isRtl,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _TimelineTwoDimensionalGrid(
                                  horizontalDetails:
                                      ScrollableDetails.horizontal(
                                    controller: _horizontalController,
                                    reverse: isRtl,
                                    physics: isPinching
                                        ? const NeverScrollableScrollPhysics()
                                        : null,
                                  ),
                                  verticalDetails: ScrollableDetails.vertical(
                                    controller: _verticalController,
                                    physics: isPinching
                                        ? const NeverScrollableScrollPhysics()
                                        : null,
                                  ),
                                  rows: _rows,
                                  rowHeights: [
                                    for (final r in _rows) _rowHeight(r),
                                  ],
                                  trackWidth: trackWidth,
                                  totalRowsHeight: totalRowsHeight,
                                  dayWidth: dayWidth,
                                  firstVisDay: firstVisDay,
                                  lastVisDay: lastVisDay,
                                  todayOffset: todayOffset,
                                  laneHeight: widget.laneHeight,
                                  rowVerticalPadding: widget.rowVerticalPadding,
                                  onEventTap: widget.onEventTap,
                                  onMergedPillTap: (bar) =>
                                      _zoomToMergedBar(bar, gridWidth, isRtl),
                                  isRtl: isRtl,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDateHeader({
    required BuildContext context,
    required double horizontalOffset,
    required double trackWidth,
    required double dayWidth,
    required int firstVisDay,
    required int lastVisDay,
    required int todayOffset,
    required bool isRtl,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dividerColor = theme.dividerColor;
    final localizations = MaterialLocalizations.of(context);
    final children = <Widget>[];

    if (todayOffset >= firstVisDay && todayOffset <= lastVisDay) {
      final todayPx = todayOffset * dayWidth;
      final markerWidth = dayWidth < 10.0 ? max(2.0, dayWidth) : dayWidth;
      children.add(
        Positioned(
          left: isRtl ? null : todayPx,
          right: isRtl ? todayPx : null,
          top: 0,
          bottom: 0,
          width: markerWidth,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withOpacity(0.75),
              border: Border(
                left: !isRtl
                    ? BorderSide(color: colorScheme.primary, width: 1.5)
                    : BorderSide.none,
                right: isRtl
                    ? BorderSide(color: colorScheme.primary, width: 1.5)
                    : BorderSide.none,
              ),
            ),
          ),
        ),
      );
    }

    var cursor = firstVisDay;
    while (cursor <= lastVisDay) {
      final d =
          DateTime(_firstDay.year, _firstDay.month, _firstDay.day + cursor);
      final nextMonth = DateTime(d.year, d.month + 1, 1);
      final daysLeftInMonth = dayNumber(nextMonth) - dayNumber(d);
      final spanDays = min(daysLeftInMonth, lastVisDay - cursor + 1);
      final startPx = cursor * dayWidth;
      final spanPx = spanDays * dayWidth;

      final visibleStartPx = max(startPx, horizontalOffset);
      final visibleSpanPx = (startPx + spanPx) - visibleStartPx;
      if (visibleSpanPx >= 36.0) {
        final monthLabel = localizations.formatMonthYear(d);
        children.add(
          Positioned(
            left: isRtl ? null : visibleStartPx,
            right: isRtl ? visibleStartPx : null,
            top: 0,
            height: widget.headerHeight * 0.48,
            width: visibleSpanPx,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                border: Border(
                  left: !isRtl
                      ? BorderSide(color: dividerColor.withOpacity(0.5))
                      : BorderSide.none,
                  right: isRtl
                      ? BorderSide(color: dividerColor.withOpacity(0.5))
                      : BorderSide.none,
                ),
              ),
              child: Text(
                monthLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ),
        );
      }
      cursor += max(1, spanDays);
    }

    final dayStep = dayWidth >= 26
        ? 1
        : dayWidth >= 14
            ? 2
            : dayWidth >= 7
                ? 5
                : 10;

    for (var i = firstVisDay; i <= lastVisDay; i++) {
      final d = DateTime(_firstDay.year, _firstDay.month, _firstDay.day + i);
      final isToday = i == todayOffset;
      final showNum = dayStep == 1 ||
          isToday ||
          d.day == 1 ||
          (d.day % dayStep == 0 && d.day <= 28);
      final nearToday = dayStep > 1 &&
          !isToday &&
          ((i - todayOffset).abs() * dayWidth) < 22.0;

      if (!showNum || nearToday) continue;

      final startPx = i * dayWidth;
      final cellW = max(dayWidth, 24.0);
      children.add(
        Positioned(
          left: isRtl ? null : startPx,
          right: isRtl ? startPx : null,
          top: widget.headerHeight * 0.48,
          bottom: 0,
          width: cellW,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 3),
              child: Text(
                '${d.day}',
                maxLines: 1,
                overflow: TextOverflow.visible,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                  color: isToday
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: isRtl ? null : -horizontalOffset,
            right: isRtl ? -horizontalOffset : null,
            top: 0,
            bottom: 0,
            width: trackWidth,
            child: Stack(children: children),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupColumn({
    required BuildContext context,
    required double verticalOffset,
    required bool isRtl,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dividerColor = theme.dividerColor;

    var y = 0.0;
    final children = <Widget>[];
    for (var i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      final h = _rowHeight(row);
      final isUngrouped = row.group == null;
      children.add(
        Positioned(
          top: y - verticalOffset,
          left: 0,
          right: 0,
          height: h,
          child: Container(
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: isUngrouped
                  ? colorScheme.surfaceContainerLow
                  : colorScheme.surface,
              border: Border(
                bottom: BorderSide(color: dividerColor),
                right:
                    isRtl ? BorderSide.none : BorderSide(color: dividerColor),
                left: isRtl ? BorderSide(color: dividerColor) : BorderSide.none,
              ),
            ),
            child: Text(
              row.group ?? widget.ungroupedLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: isUngrouped ? FontWeight.w500 : FontWeight.w600,
                fontStyle: isUngrouped ? FontStyle.italic : FontStyle.normal,
                color: isUngrouped
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      );
      y += h;
    }
    return Stack(children: children);
  }
}

class _TimelineTwoDimensionalGrid extends TwoDimensionalScrollView {
  _TimelineTwoDimensionalGrid({
    required super.horizontalDetails,
    required super.verticalDetails,
    required this.rows,
    required this.rowHeights,
    required this.trackWidth,
    required this.totalRowsHeight,
    required this.dayWidth,
    required this.firstVisDay,
    required this.lastVisDay,
    required this.todayOffset,
    required this.laneHeight,
    required this.rowVerticalPadding,
    required this.onEventTap,
    this.onMergedPillTap,
    required this.isRtl,
  }) : super(
          diagonalDragBehavior: DiagonalDragBehavior.free,
          delegate: _EmptyTwoDimensionalDelegate(),
        );

  final List<TimelineGroupRow> rows;
  final List<double> rowHeights;
  final double trackWidth;
  final double totalRowsHeight;
  final double dayWidth;
  final int firstVisDay;
  final int lastVisDay;
  final int todayOffset;
  final double laneHeight;
  final double rowVerticalPadding;
  final void Function(MarkdayEvent event, DateTime day)? onEventTap;
  final void Function(TimelineBar bar)? onMergedPillTap;
  final bool isRtl;

  @override
  TwoDimensionalChildBuilderDelegate get delegate =>
      TwoDimensionalChildBuilderDelegate(
        maxXIndex: 0,
        maxYIndex: rows.isEmpty ? -1 : rows.length - 1,
        builder: (context, vicinity) {
          final rowIndex = vicinity.yIndex;
          if (rowIndex < 0 || rowIndex >= rows.length) return null;
          return _TimelineRowTrack(
            row: rows[rowIndex],
            rowHeight: rowHeights[rowIndex],
            trackWidth: trackWidth,
            dayWidth: dayWidth,
            firstVisDay: firstVisDay,
            lastVisDay: lastVisDay,
            todayOffset: todayOffset,
            laneHeight: laneHeight,
            rowVerticalPadding: rowVerticalPadding,
            onEventTap: onEventTap,
            onMergedPillTap: onMergedPillTap,
            isRtl: isRtl,
          );
        },
      );

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) {
    return _TimelineTwoDimensionalViewport(
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalDetails.direction,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalDetails.direction,
      mainAxis: Axis.vertical,
      delegate: delegate,
      rowHeights: rowHeights,
      trackWidth: trackWidth,
      totalRowsHeight: totalRowsHeight,
    );
  }
}

class _EmptyTwoDimensionalDelegate extends TwoDimensionalChildDelegate {
  _EmptyTwoDimensionalDelegate();

  @override
  Widget? build(BuildContext context, ChildVicinity vicinity) => null;

  @override
  bool shouldRebuild(covariant TwoDimensionalChildDelegate oldDelegate) =>
      false;
}

class _TimelineTwoDimensionalViewport extends TwoDimensionalViewport {
  const _TimelineTwoDimensionalViewport({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.mainAxis,
    required super.delegate,
    required this.rowHeights,
    required this.trackWidth,
    required this.totalRowsHeight,
  });

  final List<double> rowHeights;
  final double trackWidth;
  final double totalRowsHeight;

  @override
  RenderTwoDimensionalViewport createRenderObject(BuildContext context) {
    return _RenderTimelineViewport(
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalAxisDirection,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalAxisDirection,
      mainAxis: mainAxis,
      delegate: delegate,
      childManager: context as TwoDimensionalChildManager,
      rowHeights: rowHeights,
      trackWidth: trackWidth,
      totalRowsHeight: totalRowsHeight,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderTimelineViewport renderObject,
  ) {
    renderObject
      ..horizontalOffset = horizontalOffset
      ..horizontalAxisDirection = horizontalAxisDirection
      ..verticalOffset = verticalOffset
      ..verticalAxisDirection = verticalAxisDirection
      ..mainAxis = mainAxis
      ..delegate = delegate
      ..rowHeights = rowHeights
      ..trackWidth = trackWidth
      ..totalRowsHeight = totalRowsHeight;
  }
}

class _RenderTimelineViewport extends RenderTwoDimensionalViewport {
  _RenderTimelineViewport({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.mainAxis,
    required super.delegate,
    required super.childManager,
    required List<double> rowHeights,
    required double trackWidth,
    required double totalRowsHeight,
  })  : _rowHeights = rowHeights,
        _trackWidth = trackWidth,
        _totalRowsHeight = totalRowsHeight;

  List<double> _rowHeights;
  set rowHeights(List<double> value) {
    _rowHeights = value;
    markNeedsLayout();
  }

  double _trackWidth;
  set trackWidth(double value) {
    if (_trackWidth == value) return;
    _trackWidth = value;
    markNeedsLayout();
  }

  double _totalRowsHeight;
  set totalRowsHeight(double value) {
    if (_totalRowsHeight == value) return;
    _totalRowsHeight = value;
    markNeedsLayout();
  }

  @override
  void layoutChildSequence() {
    final maxHorizontal = max(0.0, _trackWidth - viewportDimension.width);
    final maxVertical = max(0.0, _totalRowsHeight - viewportDimension.height);
    horizontalOffset.applyContentDimensions(0.0, maxHorizontal);
    verticalOffset.applyContentDimensions(0.0, maxVertical);

    if (_rowHeights.isEmpty) return;

    final topEdge = verticalOffset.pixels;
    final bottomEdge = topEdge + viewportDimension.height;
    var y = 0.0;
    for (var i = 0; i < _rowHeights.length; i++) {
      final h = _rowHeights[i];
      if (y + h >= topEdge && y <= bottomEdge) {
        final vicinity = ChildVicinity(xIndex: 0, yIndex: i);
        final child = buildOrObtainChildFor(vicinity);
        if (child != null) {
          child.layout(
            BoxConstraints.tightFor(width: _trackWidth, height: h),
            parentUsesSize: true,
          );
          parentDataOf(child).layoutOffset =
              Offset(-horizontalOffset.pixels, y - topEdge);
        }
      }
      y += h;
    }
  }
}

class _TimelineRowTrack extends StatelessWidget {
  const _TimelineRowTrack({
    required this.row,
    required this.rowHeight,
    required this.trackWidth,
    required this.dayWidth,
    required this.firstVisDay,
    required this.lastVisDay,
    required this.todayOffset,
    required this.laneHeight,
    required this.rowVerticalPadding,
    required this.onEventTap,
    this.onMergedPillTap,
    required this.isRtl,
  });

  final TimelineGroupRow row;
  final double rowHeight;
  final double trackWidth;
  final double dayWidth;
  final int firstVisDay;
  final int lastVisDay;
  final int todayOffset;
  final double laneHeight;
  final double rowVerticalPadding;
  final void Function(MarkdayEvent event, DateTime day)? onEventTap;
  final void Function(TimelineBar bar)? onMergedPillTap;
  final bool isRtl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dividerColor = theme.dividerColor;
    final children = <Widget>[];

    if (dayWidth >= 14) {
      for (var d = firstVisDay; d <= lastVisDay; d++) {
        final startPx = d * dayWidth;
        children.add(
          Positioned(
            left: isRtl ? null : startPx,
            right: isRtl ? startPx : null,
            top: 0,
            bottom: 0,
            width: 1,
            child: ColoredBox(color: dividerColor.withOpacity(0.25)),
          ),
        );
      }
    }

    if (todayOffset >= firstVisDay && todayOffset <= lastVisDay) {
      final todayPx = todayOffset * dayWidth;
      children.add(
        Positioned(
          left: isRtl ? null : todayPx,
          right: isRtl ? todayPx : null,
          top: 0,
          bottom: 0,
          width: max(2.0, dayWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.primary.withOpacity(0.10),
              border: Border(
                left: !isRtl
                    ? BorderSide(
                        color: colorScheme.primary.withOpacity(0.65),
                        width: 1.5,
                      )
                    : BorderSide.none,
                right: isRtl
                    ? BorderSide(
                        color: colorScheme.primary.withOpacity(0.65),
                        width: 1.5,
                      )
                    : BorderSide.none,
              ),
            ),
          ),
        ),
      );
    }

    final minPx = firstVisDay * dayWidth - 120.0;
    final maxPx = (lastVisDay + 1) * dayWidth + 120.0;
    final topPad = rowVerticalPadding / 2;
    for (final bar in row.bars) {
      if (bar.left + bar.width < minPx || bar.left > maxPx) continue;
      final pillColor = bar.event.color ?? colorScheme.primary;
      final onPillColor =
          ThemeData.estimateBrightnessForColor(pillColor) == Brightness.dark
              ? Colors.white
              : Colors.black87;
      final hasRoomForLabel = bar.width >= 22.0;

      Widget pill = Material(
        color: pillColor,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: bar.isMerged
              ? (onMergedPillTap == null ? null : () => onMergedPillTap!(bar))
              : (onEventTap == null
                  ? null
                  : () => onEventTap!(bar.event, bar.day)),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: hasRoomForLabel ? 6 : 0,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: hasRoomForLabel
                  ? Text(
                      bar.displayLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onPillColor,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      if (!hasRoomForLabel || bar.isMerged) {
        pill = Tooltip(message: bar.displayLabel, child: pill);
      }
      children.add(
        Positioned(
          left: isRtl ? null : bar.left,
          right: isRtl ? bar.left : null,
          top: topPad + bar.lane * laneHeight + 2,
          width: bar.width,
          height: laneHeight - 4,
          child: Semantics(
            button: true,
            label: bar.displayLabel,
            child: pill,
          ),
        ),
      );
    }
    return Container(
      width: trackWidth,
      height: rowHeight,
      decoration: BoxDecoration(
        color: row.group == null
            ? colorScheme.surfaceContainerLowest
            : colorScheme.surface,
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: Stack(children: children),
    );
  }
}
