import '../markday_event.dart';
import '../material.dart';

class EventMarkers extends StatelessWidget {
  const EventMarkers({super.key, required this.events, this.isFaded = false});
  final List<MarkdayEvent> events;
  final bool isFaded;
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
              child: MarkerDot(
                color: isFaded
                    ? (event.color ?? fallback).withAlpha(97)
                    : event.color ?? fallback,
              ),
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
