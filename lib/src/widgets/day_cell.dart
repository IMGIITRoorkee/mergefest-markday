import '../material.dart';

import '../markday_event.dart';
import 'event_markers.dart';

class DayCell extends StatelessWidget {
  const DayCell({
    super.key,
    required this.day,
    required this.events,
    required this.isOutsideMonth,
    required this.isToday,
    required this.isEnabled,
    required this.isSelected,
    this.isFocused = false,
    required this.isWeekend,
    required this.onTap,
    this.barsAreaHeight = 0,
    this.isPast = false,
  });

  final DateTime day;
  final List<MarkdayEvent> events;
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final Color textColor;
    if (!isEnabled) {
      // Material's disabled-text opacity (38%).
      textColor = colors.onSurface.withAlpha(97);
    } else if (isSelected) {
      textColor = colors.onPrimary;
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

    return InkWell(
      canRequestFocus: false,
      onTap: isEnabled ? onTap : null,
      customBorder: barsAreaHeight > 0
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
          : const CircleBorder(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const SizedBox(height: topPadding),
          Container(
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
          ),
          const SizedBox(height: markersGap),
          EventMarkers(events: events, isFaded: isPast),
        ],
      ),
    );
  }
}
