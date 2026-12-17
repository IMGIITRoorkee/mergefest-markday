import '../markday_event.dart';
import '../material.dart';

/// How event indicators are drawn under a day number.
enum MarkdayMarkerStyle {
  /// Up to three small circular dots, one per event.
  dots,

  /// A single short rounded bar, split into coloured segments when a day's
  /// events have different colours.
  bar,
}

class EventMarkers extends StatelessWidget {
  const EventMarkers({
    super.key,
    required this.events,
    this.markerStyle = MarkdayMarkerStyle.dots,
  });

  final List<MarkdayEvent> events;
  final MarkdayMarkerStyle markerStyle;

  static const int maxDots = 3;

  @override
  Widget build(BuildContext context) {
    final fallback = Theme.of(context).colorScheme.primary;

    if (markerStyle == MarkdayMarkerStyle.bar) {
      final colors = [
        for (final event in events.take(maxDots)) event.color ?? fallback,
      ];
      return SizedBox(
        height: MarkerDot.size,
        child: colors.isEmpty ? null : Center(child: MarkerBar(colors: colors)),
      );
    }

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

class MarkerBar extends StatelessWidget {
  const MarkerBar({super.key, required this.colors});

  final List<Color> colors;

  static const double width = 24;
  static const double height = 4;
  static const double segmentGap = 2;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    if (colors.length == 1) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colors.first,
          borderRadius: radius,
        ),
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: width,
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < colors.length; i++) ...[
              if (i > 0) const SizedBox(width: segmentGap),
              Expanded(child: ColoredBox(color: colors[i])),
            ],
          ],
        ),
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
