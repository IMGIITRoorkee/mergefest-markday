import '../markday_event.dart';
import '../material.dart';

class EventMarkers extends StatelessWidget {
  const EventMarkers({super.key, required this.events});

  final List<MarkdayEvent> events;

  static const int maxDots = 3;

  @override
  Widget build(BuildContext context) {
    final fallback = Theme.of(context).colorScheme.primary;

    return SizedBox(
      height: MarkerDot.size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final event in events.take(maxDots))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: MarkerDot(color: event.color ?? fallback),
            ),
        ],
      ),
    );
  }
}

class MarkerDot extends StatelessWidget {
  const MarkerDot({super.key, required this.color});

  final Color color;

  static const double size = 6;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
