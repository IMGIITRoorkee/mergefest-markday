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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final Color textColor;
    if (!isEnabled) {
      // Material's disabled-text opacity (38%).
      textColor = colors.onSurface.withAlpha(97);
    } else if (isSelected) {
      textColor = colors.onPrimary;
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
      customBorder: const CircleBorder(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(2),
            decoration: isFocused
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.onSurface, width: 2),
                  )
                : null,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? colors.primary
                    : isFocused
                        ? colors.primaryContainer.withAlpha(110)
                        : null,
                border: isToday && !isSelected
                    ? Border.all(color: colors.primary)
                    : null,
              ),
              child: Text(
                MaterialLocalizations.of(context).formatDecimal(day.day),
                style: TextStyle(color: textColor),
              ),
            ),
          ),
          const SizedBox(height: 4),
          EventMarkers(events: events),
        ],
      ),
    );
  }
}
