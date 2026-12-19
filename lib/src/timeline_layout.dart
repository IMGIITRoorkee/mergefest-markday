import 'dart:math';

import 'date_utils.dart';
import 'markday_event.dart';
import 'recurrence.dart';

class TimelineBar {
  const TimelineBar({
    required this.event,
    required this.day,
    required this.startDayOffset,
    required this.daySpan,
    required this.lane,
    required this.left,
    required this.width,
  });

  final MarkdayEvent event;
  final DateTime day;
  final int startDayOffset;
  final int daySpan;
  final int lane;
  final double left;
  final double width;
}

class TimelineGroupRow {
  const TimelineGroupRow({
    required this.group,
    required this.bars,
    required this.laneCount,
  });

  final String? group;
  final List<TimelineBar> bars;
  final int laneCount;
}

const double kBarHorizontalGap = 3.0;

List<String?> orderTimelineGroups(
  List<MarkdayEvent> events, {
  required DateTime today,
  DateTime? horizon,
  List<String>? groupOrder,
}) {
  final todayNorm = dateOnly(today);
  final searchEnd = horizon != null
      ? dateOnly(horizon)
      : DateTime(todayNorm.year + 2, todayNorm.month, todayNorm.day);

  final seenNamed = <String>[];
  final seenSet = <String>{};
  var hasUngrouped = false;
  final earliestUpcoming = <String, int>{};

  for (final event in events) {
    final g = event.group;
    if (g == null) {
      hasUngrouped = true;
      continue;
    }
    if (seenSet.add(g)) {
      seenNamed.add(g);
    }

    final startNorm = dateOnly(event.date);
    DateTime? firstUpcoming;
    if (event.recurrence == null) {
      if (!startNorm.isBefore(todayNorm)) {
        firstUpcoming = startNorm;
      }
    } else {
      final occ = occurrencesBetween(event, todayNorm, searchEnd);
      if (occ.isNotEmpty) {
        firstUpcoming = dateOnly(occ.first);
      }
    }

    if (firstUpcoming != null) {
      final dn = dayNumber(firstUpcoming);
      final prev = earliestUpcoming[g];
      if (prev == null || dn < prev) {
        earliestUpcoming[g] = dn;
      }
    }
  }

  final ordered = <String?>[];
  final placed = <String>{};

  if (groupOrder != null) {
    for (final g in groupOrder) {
      if (seenSet.contains(g) && placed.add(g)) {
        ordered.add(g);
      }
    }
  }

  final remaining = [
    for (final g in seenNamed)
      if (!placed.contains(g)) g,
  ];

  final indexMap = {for (var i = 0; i < remaining.length; i++) remaining[i]: i};
  remaining.sort((a, b) {
    final da = earliestUpcoming[a];
    final db = earliestUpcoming[b];
    if (da != null && db != null) {
      final cmp = da.compareTo(db);
      return cmp != 0 ? cmp : indexMap[a]!.compareTo(indexMap[b]!);
    }
    if (da != null) return -1;
    if (db != null) return 1;
    return indexMap[a]!.compareTo(indexMap[b]!);
  });

  ordered.addAll(remaining);
  if (hasUngrouped) {
    ordered.add(null);
  }
  return ordered;
}

TimelineGroupRow layoutGroupOccurrences({
  required String? group,
  required List<MarkdayEvent> events,
  required DateTime firstDay,
  required DateTime lastDay,
  required double dayWidth,
}) {
  final firstNum = dayNumber(firstDay);

  final raw = <({MarkdayEvent event, DateTime day, int offset})>[];
  for (final event in events) {
    if (event.group != group) continue;
    for (final occ in occurrencesBetween(event, firstDay, lastDay)) {
      raw.add((
        event: event,
        day: occ,
        offset: dayNumber(occ) - firstNum,
      ));
    }
  }

  raw.sort((a, b) {
    final cmp = a.offset.compareTo(b.offset);
    if (cmp != 0) return cmp;
    return compareTimeOfDay(a.day, b.day);
  });

  // Pack lanes by day-offset intervals so each group's laneCount and row height
  // remain completely steady across all zoom levels.
  final laneEndOffsets = <int>[];
  final bars = <TimelineBar>[];

  for (final item in raw) {
    final end = item.event.end;
    var span = 1;
    if (end != null) {
      final startNum = dayNumber(item.event.date);
      final isMidnight = end.hour == 0 &&
          end.minute == 0 &&
          end.second == 0 &&
          end.millisecond == 0 &&
          end.microsecond == 0;
      final endNum = dayNumber(end) - (isMidnight ? 1 : 0);
      if (endNum > startNum) {
        span = endNum - startNum + 1;
      }
    }

    final startOffset = item.offset;
    final endOffset = startOffset + span - 1;

    var assignedLane = -1;
    for (var lane = 0; lane < laneEndOffsets.length; lane++) {
      if (laneEndOffsets[lane] < startOffset) {
        assignedLane = lane;
        break;
      }
    }

    if (assignedLane == -1) {
      assignedLane = laneEndOffsets.length;
      laneEndOffsets.add(endOffset);
    } else {
      laneEndOffsets[assignedLane] = endOffset;
    }

    final left = startOffset * dayWidth;
    final width = max(4.0, span * dayWidth - kBarHorizontalGap);

    bars.add(
      TimelineBar(
        event: item.event,
        day: item.day,
        startDayOffset: startOffset,
        daySpan: span,
        lane: assignedLane,
        left: left,
        width: width,
      ),
    );
  }

  return TimelineGroupRow(
    group: group,
    bars: bars,
    laneCount: max(1, laneEndOffsets.length),
  );
}

double zoomScrollOffset({
  required double currentScrollOffset,
  required double localFocalX,
  required double viewportWidth,
  required double oldDayWidth,
  required double newDayWidth,
  required double maxScrollExtent,
  bool isRtl = false,
}) {
  if (oldDayWidth <= 0 || newDayWidth <= 0) return currentScrollOffset;
  final leadingFocalX = isRtl ? (viewportWidth - localFocalX) : localFocalX;
  final anchorDay = (currentScrollOffset + leadingFocalX) / oldDayWidth;
  final nextOffset = (anchorDay * newDayWidth) - leadingFocalX;
  return nextOffset.clamp(0.0, max(0.0, maxScrollExtent));
}

(int, int) visibleDayRange({
  required double scrollOffset,
  required double viewportWidth,
  required double dayWidth,
  required int totalDays,
  double bufferPixels = 160.0,
}) {
  if (totalDays <= 0 || dayWidth <= 0) return (0, -1);
  final startX = max(0.0, scrollOffset - bufferPixels);
  final endX = scrollOffset + viewportWidth + bufferPixels;
  final first = (startX / dayWidth).floor().clamp(0, totalDays - 1);
  final last = (endX / dayWidth).ceil().clamp(0, totalDays - 1);
  return (first, last);
}
