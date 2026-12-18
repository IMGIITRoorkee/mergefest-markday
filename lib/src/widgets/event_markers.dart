import 'package:flutter/rendering.dart' show OverflowBoxFit;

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

  const EventMarkers({super.key, required this.events, this.isFaded = false});
  final List<MarkdayEvent> events;
  final bool isFaded;
  static const int maxDots = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallback = theme.colorScheme.primary;
    final extra = events.length - maxDots;

    // FittedBox asserts on a zero-width child in Flutter 3.24.
    if (events.isEmpty) return const SizedBox(height: MarkerDot.size);

    if (markerStyle == MarkdayMarkerStyle.bar) {
      final colors = [
        for (final event in events.take(maxDots)) event.color ?? fallback,
      ];
      return SizedBox(
        height: MarkerDot.size,
        child: colors.isEmpty ? null : Center(child: MarkerBar(colors: colors)),
      );
    }

    // The row keeps the dots' height. A narrow cell scales it down instead of
    // overflowing.
    return SizedBox(
      height: MarkerDot.size,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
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
            if (extra > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 2),
                // The text is taller than a dot, so let it spill into the
                // spare space of the cell instead of growing the row.
                child: SizedBox(
                  height: MarkerDot.size,
                  child: OverflowBox(
                    maxHeight: double.infinity,
                    fit: OverflowBoxFit.deferToChild,
                    child: Text(
                      '+$extra',
                      // The dots are not read, so say the total, not "more".
                      semanticsLabel: '${events.length} events',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        height: 1,
                        color: isFaded
                            ? theme.colorScheme.onSurfaceVariant.withAlpha(97)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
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
