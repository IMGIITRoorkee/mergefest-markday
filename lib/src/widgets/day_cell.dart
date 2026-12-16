import '../markday_event.dart';
import '../material.dart';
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
    required this.isWeekend,
    required this.onTap,
    this.barsAreaHeight = 0,
  });

  final DateTime day;
  final List<MarkdayEvent> events;
  final bool isOutsideMonth;
  final bool isToday;
  final bool isEnabled;
  final bool isSelected;
  final bool isWeekend;
  final VoidCallback onTap;
  final double barsAreaHeight;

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
      onTap: isEnabled ? onTap : null,
      customBorder: barsAreaHeight > 0
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
          : const CircleBorder(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const SizedBox(height: 5),
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? colors.primary : null,
              border: isToday && !isSelected
                  ? Border.all(color: colors.primary)
                  : null,
            ),
            child: Text(
              MaterialLocalizations.of(context).formatDecimal(day.day),
              style: TextStyle(color: textColor),
            ),
          ),
          const SizedBox(height: 4),
          EventMarkers(events: events),
        ],
      ),
    );
  }
}
