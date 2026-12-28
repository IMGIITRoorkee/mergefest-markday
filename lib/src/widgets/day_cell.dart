import '../material.dart';

import '../markday_event.dart';
import 'event_markers.dart';

/// The default `eventCountLabel` of the calendars.
String englishEventCount(int count) => count == 1 ? '1 event' : '$count events';

class DayCell extends StatelessWidget {
  const DayCell({
    super.key,
    required this.day,
    required this.events,
    required this.eventCount,
    required this.eventCountLabel,
    required this.isOutsideMonth,
    required this.isToday,
    required this.isEnabled,
    required this.isSelected,
    this.isFocused = false,
    required this.isWeekend,
    required this.onTap,
    this.barsAreaHeight = 0,
    this.joinsPrevious = false,
    this.joinsNext = false,
    this.isPast = false,
  });

  final DateTime day;

  /// The events drawn as dots: only the single-day ones.
  final List<MarkdayEvent> events;

  /// All the events on [day], including the multi-day ones drawn as bars.
  final int eventCount;
  final String Function(int count) eventCountLabel;
  final bool isOutsideMonth;
  final bool isToday;
  final bool isEnabled;
  final bool isSelected;
  final bool isFocused;
  final bool isWeekend;
  final VoidCallback onTap;
  final double barsAreaHeight;
  final bool isPast;

  static const double topPadding = 5;
  static const double dayNumberSize = 32;
  static const double markersGap = 4;
  static const double barsTop =
      topPadding + dayNumberSize + markersGap + MarkerDot.size;

  /// Whether the range band covers the half of the cell facing the previous
  /// day (the left half, or the right one in right-to-left languages).
  /// Days strictly inside a range have both halves.
  final bool joinsPrevious;

  /// Whether the range band covers the half facing the next day.
  final bool joinsNext;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final inBand = (joinsPrevious || joinsNext) && !isSelected;

    final localizations = MaterialLocalizations.of(context);
    final semanticLabel = [
      localizations.formatFullDate(day),
      if (isToday) localizations.currentDateLabel,
      if (eventCount > 0) eventCountLabel(eventCount),
    ].join(', ');

    final Color textColor;
    if (!isEnabled) {
      // Material's disabled-text opacity (38%).
      textColor = colors.onSurface.withAlpha(97);
    } else if (isSelected) {
      textColor = colors.onPrimary;
    } else if (inBand) {
      // Days from other months, and past days when they're dimmed, stay
      // faded inside the band.
      textColor = isPast
          ? colors.onPrimaryContainer.withAlpha(97)
          : isOutsideMonth
              ? colors.onPrimaryContainer.withAlpha(166)
              : colors.onPrimaryContainer;
    } else if (isPast) {
      textColor =
          (isOutsideMonth ? colors.outline : colors.onSurface).withAlpha(97);
    } else if (isOutsideMonth) {
      textColor = colors.outline;
    } else if (isWeekend) {
      textColor = colors.error;
    } else {
      textColor = colors.onSurface;
    }

    // One node for the whole cell, so a screen reader says the full date
    // rather than the bare number, dots and "+N".
    return Semantics(
      container: true,
      button: true,
      enabled: isEnabled,
      selected: isSelected || joinsPrevious || joinsNext,
      label: semanticLabel,
      onTap: isEnabled ? onTap : null,
      excludeSemantics: true,
      child: InkWell(
        canRequestFocus: false,
        onTap: isEnabled ? onTap : null,
        customBorder: barsAreaHeight > 0
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
            : const CircleBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(height: topPadding),
            SizedBox(
              // Full width, so the band meets the next cell with no gap.
              width: double.infinity,
              height: dayNumberSize,
              child: LayoutBuilder(
                builder: (context, box) {
                  final half = box.maxWidth / 2;
                  return Stack(
                    alignment: Alignment.center,
                    // The band reaches 1px into the next cell, so no thin seam
                    // shows between days when the cell width is fractional.
                    clipBehavior: Clip.none,
                    children: [
                      if (joinsPrevious || joinsNext)
                        // Start and end, so the band also joins the right days
                        // in right-to-left languages.
                        PositionedDirectional(
                          top: 0,
                          bottom: 0,
                          start: joinsPrevious ? -1 : half,
                          end: joinsNext ? -1 : half,
                          child: ColoredBox(color: colors.primaryContainer),
                        ),
                      _circle(colors, textColor, context),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: markersGap),
            EventMarkers(events: events, isFaded: isPast),
          ],
        ),
      ),
    );
  }

  Widget _circle(ColorScheme colors, Color textColor, BuildContext context) {
    return Container(
      width: dayNumberSize,
      height: dayNumberSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected
            ? colors.primary
            : isFocused
                ? colors.primaryContainer.withAlpha(110)
                : null,
        border: isFocused
            ? Border.all(color: colors.onSurface, width: 2)
            : (isToday && !isSelected
                ? Border.all(color: colors.primary)
                : null),
      ),
      child: Text(
        MaterialLocalizations.of(context).formatDecimal(day.day),
        style: TextStyle(color: textColor),
      ),
    );
  }
}
