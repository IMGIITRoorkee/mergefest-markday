import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../color_contrast.dart';
import '../markday_event.dart';
import '../material.dart';

class EventMarkers extends StatelessWidget {
  const EventMarkers({super.key, required this.events, this.isFaded = false});
  final List<MarkdayEvent> events;
  final bool isFaded;
  static const int maxDots = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final fallback = theme.colorScheme.primary;
    final extra = events.length - maxDots;

    // FittedBox asserts on a zero-width child in Flutter 3.24.
    if (events.isEmpty) return const SizedBox(height: MarkerDot.size);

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
                  color: (() {
                    final visible = ensureVisibleColor(
                      event.color ?? fallback,
                      surface,
                    );
                    return isFaded ? visible.withAlpha(97) : visible;
                  })(),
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
                        color: (() {
                          final visible = ensureVisibleColor(
                            theme.colorScheme.onSurfaceVariant,
                            surface,
                          );
                          return isFaded ? visible.withAlpha(97) : visible;
                        })(),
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
