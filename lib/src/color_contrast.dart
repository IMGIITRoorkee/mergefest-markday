import 'dart:math';

import 'material.dart';

/// WCAG 2.1 contrast ratio between [first] and [second], from `1.0` to `21.0`.
double colorContrastRatio(Color first, Color second) {
  final l1 = first.computeLuminance();
  final l2 = second.computeLuminance();
  final lighter = max(l1, l2);
  final darker = min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Returns [color] unchanged when its contrast ratio against [background] is
/// already at least [minContrast] (3.0 by default for graphical marks).
///
/// Otherwise nudges [color]'s lightness lighter (on dark backgrounds) or
/// darker (on light backgrounds) while preserving its hue until it reaches
/// [minContrast].
Color ensureVisibleColor(
  Color color,
  Color background, {
  double minContrast = 3.0,
}) {
  if (colorContrastRatio(color, background) >= minContrast) {
    return color;
  }

  final lighten = background.computeLuminance() < 0.5;
  final hsl = HSLColor.fromColor(color);
  var low = lighten ? hsl.lightness : 0.0;
  var high = lighten ? 1.0 : hsl.lightness;

  final extreme = hsl.withLightness(lighten ? 1.0 : 0.0).toColor();
  if (colorContrastRatio(extreme, background) < minContrast) {
    final oppositeLighten = !lighten;
    low = oppositeLighten ? hsl.lightness : 0.0;
    high = oppositeLighten ? 1.0 : hsl.lightness;
    for (var i = 0; i < 24; i++) {
      final mid = (low + high) / 2;
      final candidate = hsl.withLightness(mid).toColor();
      if (colorContrastRatio(candidate, background) >= minContrast) {
        if (oppositeLighten) {
          high = mid;
        } else {
          low = mid;
        }
      } else {
        if (oppositeLighten) {
          low = mid;
        } else {
          high = mid;
        }
      }
    }
    return hsl.withLightness(oppositeLighten ? high : low).toColor();
  }

  for (var i = 0; i < 24; i++) {
    final mid = (low + high) / 2;
    final candidate = hsl.withLightness(mid).toColor();
    if (colorContrastRatio(candidate, background) >= minContrast) {
      if (lighten) {
        high = mid;
      } else {
        low = mid;
      }
    } else {
      if (lighten) {
        low = mid;
      } else {
        high = mid;
      }
    }
  }

  return hsl.withLightness(lighten ? high : low).toColor();
}
