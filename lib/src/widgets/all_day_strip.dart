import 'dart:math';

import '../color_contrast.dart';
import '../event_layout.dart';
import '../material.dart';
import '../week_layout.dart';
import 'week_bars.dart';
import 'week_blocks.dart';

/// The strip above the week view's hours, with a bar for each event that
/// [showsInAllDayStrip] picks. Laid out by [allDayStripLayout], so a bar keeps
/// its line across the week, as in the month grid.
///
/// Shows at most [maxLines] lines. If there are more, the last line has a
/// "+N" under each day for the bars there was no room for.
class AllDayStrip extends StatelessWidget {
  const AllDayStrip({
    super.key,
    required this.layout,
    required this.maxLines,
    this.onBarTap,
    this.onMoreTap,
    this.allDayLabel = 'All day',
  }) : assert(maxLines > 0, 'maxLines must be more than 0');

  final WeekBarLayout layout;
  final int maxLines;
  final void Function(WeekBarSegment segment)? onBarTap;

  /// Gets the day of the "+N" that was tapped, 0 for the first day shown.
  final void Function(int day)? onMoreTap;
  final String allDayLabel;

  static const double _gap = 2;
  static const double _fontSize = 10;

  /// How tall a bar is: room for a line of text, and more with large text.
  static double barHeight(BuildContext context) =>
      max(18, MediaQuery.textScalerOf(context).scale(_fontSize) * 1.1 + 6);

  /// How tall the strip is for [layout], or 0 if the week has nothing for it.
  static double height(
    BuildContext context,
    WeekBarLayout layout,
    int maxLines,
  ) {
    final lines = min(layout.lineCount, maxLines);
    return lines == 0 ? 0 : lines * (barHeight(context) + _gap) + _gap;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fallbackColor = colors.primary;
    final surface = colors.surface;
    final barHeight = AllDayStrip.barHeight(context);
    final overflows = layout.lineCount > maxLines;
    final barLines = overflows ? maxLines - 1 : layout.lineCount;
    double top(int line) => _gap + line * (barHeight + _gap);

    return LayoutBuilder(
      builder: (context, constraints) {
        final dayWidth = constraints.maxWidth / 7;

        return Stack(
          children: [
            for (final segment in layout.segments)
              if (segment.line < barLines)
                _bar(context, segment, dayWidth, top(segment.line), barHeight,
                    fallbackColor, surface),
            if (overflows)
              for (var day = 0; day < 7; day++)
                if (_hiddenOn(day, barLines) case final hidden
                    when hidden.isNotEmpty)
                  PositionedDirectional(
                    start: day * dayWidth + 1,
                    width: max(0, dayWidth - 2),
                    top: top(barLines),
                    height: barHeight,
                    child: _StripMore(
                      hidden: hidden,
                      allDayLabel: allDayLabel,
                      onTap: onMoreTap == null ? null : () => onMoreTap!(day),
                    ),
                  ),
          ],
        );
      },
    );
  }

  /// The bars on [day] that don't fit in the first [lines] lines.
  List<WeekBarSegment> _hiddenOn(int day, int lines) => [
        for (final segment in layout.segments)
          if (segment.line >= lines &&
              segment.startCol <= day &&
              day <= segment.endCol)
            segment,
      ];

  Widget _bar(
    BuildContext context,
    WeekBarSegment segment,
    double dayWidth,
    double top,
    double height,
    Color fallbackColor,
    Color surface,
  ) {
    // A gap at each end, unless it goes on into the week before or after.
    final startInset = segment.continuesFromPrevious ? 0.0 : 2.0;
    final endInset = segment.continuesToNext ? 0.0 : 2.0;
    final days = segment.endCol - segment.startCol + 1;
    final onTap = onBarTap == null ? null : () => onBarTap!(segment);

    return PositionedDirectional(
      start: segment.startCol * dayWidth + startInset,
      width: max(0, days * dayWidth - startInset - endInset),
      top: top,
      height: height,
      child: Semantics(
        container: true,
        button: onTap != null,
        label: _label(context, segment, allDayLabel: allDayLabel),
        onTap: onTap,
        excludeSemantics: true,
        // An InkWell rather than a GestureDetector, so that Tab gets to it and
        // Enter or Space press it, like the blocks in the hours. It's on top
        // of the bar, so that its focus and press highlights show.
        child: Stack(
          fit: StackFit.expand,
          children: [
            EventBar(
              segment: segment,
              color: ensureVisibleColor(
                segment.event.color ?? fallbackColor,
                surface,
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                // The same corners as the bar, mirrored right to left.
                customBorder: RoundedRectangleBorder(
                  borderRadius: BorderRadiusDirectional.horizontal(
                    start: segment.continuesFromPrevious
                        ? Radius.zero
                        : const Radius.circular(4),
                    end: segment.continuesToNext
                        ? Radius.zero
                        : const Radius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _label(BuildContext context, WeekBarSegment segment,
        {String allDayLabel = 'All day'}) =>
    eventLabel(
      context,
      segment.event.title,
      segment.occurrenceStart,
      occurrenceEnd(segment.event, segment.occurrenceStart),
      withDates: true,
      isAllDay: segment.event.isAllDay,
      allDayLabel: allDayLabel,
    );

class _StripMore extends StatelessWidget {
  const _StripMore(
      {required this.hidden, this.onTap, this.allDayLabel = 'All day'});

  final List<WeekBarSegment> hidden;
  final VoidCallback? onTap;
  final String allDayLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count =
        MaterialLocalizations.of(context).formatDecimal(hidden.length);
    final borderRadius = BorderRadius.circular(4);

    return Semantics(
      container: true,
      button: onTap != null,
      label: [
        '+$count',
        for (final segment in hidden)
          _label(context, segment, allDayLabel: allDayLabel),
      ].join('\n'),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.secondaryContainer,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '+$count',
                // Otherwise the plus ends up after the number in Arabic.
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: AllDayStrip._fontSize,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: colors.onSecondaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
