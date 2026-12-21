import 'dart:math';

import '../color_contrast.dart';
import '../date_utils.dart';
import '../event_layout.dart';
import '../material.dart';

class WeekBarsOverlay extends StatelessWidget {
  const WeekBarsOverlay({
    super.key,
    required this.layout,
    this.week = const [],
    this.today,
    this.dimPastDays = false,
  });

  final WeekBarLayout layout;
  final List<DateTime> week;
  final DateTime? today;
  final bool dimPastDays;

  static const double barHeight = 14;
  static const double barSpacing = 2;
  static const double overflowHeight = 12;
  static const double topGap = 4;
  static const double bottomPadding = 4;
  static const int maxBarLines = 3;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final fallbackColor = Theme.of(context).colorScheme.primary;
    final overflowColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final effectiveToday = dimPastDays && week.length == 7 ? today : null;
    final todayNumber =
        effectiveToday == null ? null : dayNumber(effectiveToday);
    final visibleLines = min(layout.lineCount, maxBarLines);
    final overflowCounts = layout.overflowCounts(maxBarLines);
    final hasOverflow = overflowCounts.any((count) => count > 0);
    final overflowTop =
        topGap + visibleLines * barHeight + (visibleLines - 1) * barSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = constraints.maxWidth / 7;

        return Stack(
          children: [
            for (final segment in layout.segments)
              if (segment.line < maxBarLines)
                ..._buildSegmentBars(
                  segment: segment,
                  cellWidth: cellWidth,
                  fallbackColor: fallbackColor,
                  surface: surface,
                  effectiveToday: effectiveToday,
                ),
            if (hasOverflow)
              for (var col = 0; col < 7; col++)
                if (overflowCounts[col] > 0)
                  PositionedDirectional(
                    start: col * cellWidth,
                    top: overflowTop,
                    width: cellWidth,
                    height: overflowHeight,
                    child: Center(
                      child: Text(
                        '+${overflowCounts[col]}',
                        style: TextStyle(
                          fontSize: 10,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: todayNumber != null &&
                                  dayNumber(week[col]) < todayNumber
                              ? overflowColor.withAlpha(97)
                              : overflowColor,
                        ),
                      ),
                    ),
                  ),
          ],
        );
      },
    );
  }

  List<Widget> _buildSegmentBars({
    required WeekBarSegment segment,
    required double cellWidth,
    required Color fallbackColor,
    required Color surface,
    required DateTime? effectiveToday,
  }) {
    final color =
        ensureVisibleColor(segment.event.color ?? fallbackColor, surface);
    final pastCols = effectiveToday == null
        ? 0
        : segment.pastColumnCount(week, effectiveToday);
    final spanCols = segment.endCol - segment.startCol + 1;

    if (pastCols == 0) {
      return [
        _buildPositionedBar(
          segment: segment,
          cellWidth: cellWidth,
          color: color,
        ),
      ];
    }

    if (pastCols >= spanCols) {
      return [
        _buildPositionedBar(
          segment: segment,
          cellWidth: cellWidth,
          color: color,
          isFaded: true,
        ),
      ];
    }

    final (pastPart, activePart) = segment.splitAt(segment.startCol + pastCols);
    return [
      _buildPositionedBar(
        segment: pastPart,
        cellWidth: cellWidth,
        color: color,
        isFaded: true,
        showTitle: false,
      ),
      _buildPositionedBar(
        segment: activePart,
        cellWidth: cellWidth,
        color: color,
      ),
    ];
  }

  Widget _buildPositionedBar({
    required WeekBarSegment segment,
    required double cellWidth,
    required Color color,
    bool isFaded = false,
    bool showTitle = true,
  }) {
    final startInset = segment.continuesFromPrevious ? 0.0 : 2.0;
    final endInset = segment.continuesToNext ? 0.0 : 2.0;
    final spanCols = segment.endCol - segment.startCol + 1;
    final width = max(0.0, spanCols * cellWidth - startInset - endInset);

    return PositionedDirectional(
      start: segment.startCol * cellWidth + startInset,
      top: topGap + segment.line * (barHeight + barSpacing),
      width: width,
      height: barHeight,
      child: EventBar(
        segment: segment,
        color: color,
        isFaded: isFaded,
        showTitle: showTitle,
      ),
    );
  }
}

class EventBar extends StatelessWidget {
  const EventBar({
    super.key,
    required this.segment,
    required this.color,
    this.isFaded = false,
    this.showTitle = true,
  });

  final WeekBarSegment segment;
  final Color color;
  final bool isFaded;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final fillColor = isFaded ? color.withAlpha(97) : color;
    final isDark =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark;
    final candidateText =
        isDark ? const Color(0xFFFAFAFA) : const Color(0xFF1A1A1A);
    final textColor = isFaded
        ? Theme.of(context).colorScheme.onSurface.withAlpha(97)
        : ensureVisibleColor(candidateText, color, minContrast: 4.5);
    const radius = Radius.circular(4);

    return Container(
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadiusDirectional.horizontal(
          start: segment.continuesFromPrevious ? Radius.zero : radius,
          end: segment.continuesToNext ? Radius.zero : radius,
        ),
      ),
      child: showTitle
          ? Text(
              segment.event.title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.1,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            )
          : null,
    );
  }
}

double weekBarsAreaHeight(WeekBarLayout layout) {
  if (layout.lineCount == 0) return 0;
  final visibleLines = min(layout.lineCount, WeekBarsOverlay.maxBarLines);
  final hasOverflow = layout.lineCount > WeekBarsOverlay.maxBarLines;
  return WeekBarsOverlay.topGap +
      visibleLines * WeekBarsOverlay.barHeight +
      (visibleLines - 1) * WeekBarsOverlay.barSpacing +
      (hasOverflow ? WeekBarsOverlay.overflowHeight : 0) +
      WeekBarsOverlay.bottomPadding;
}
