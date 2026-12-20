// ignore_for_file: deprecated_member_use
import 'dart:math';

import 'material.dart';

/// WCAG 2.1 contrast ratio between [foreground] and [background], from `1.0` to `21.0`.
///
/// If [foreground] is translucent, it is composited over [background] first via
/// [Color.alphaBlend] so the measured ratio reflects its rendered appearance.
double colorContrastRatio(Color foreground, Color background) {
  final effectiveForeground = foreground.opacity < 1.0
      ? Color.alphaBlend(foreground, background)
      : foreground;
  final l1 = effectiveForeground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = max(l1, l2);
  final darker = min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Returns [color] unchanged when its contrast ratio against [background] is
/// already at least [minContrast] (3.0 by default for graphical marks).
///
/// Otherwise nudges [color]'s lightness lighter (on dark backgrounds) or
/// darker (on light backgrounds) while preserving its hue and alpha until it
/// reaches [minContrast] (or the highest achievable contrast at that alpha).
Color ensureVisibleColor(
  Color color,
  Color background, {
  double minContrast = 3.0,
}) {
  if (colorContrastRatio(color, background) >= minContrast) {
    return color;
  }

  final hsl = HSLColor.fromColor(color);
  var lighten = background.computeLuminance() < 0.5;
  final preferredExtreme = hsl.withLightness(lighten ? 1.0 : 0.0).toColor();
  final preferredContrast = colorContrastRatio(preferredExtreme, background);
  if (preferredContrast < minContrast) {
    final oppositeExtreme = hsl.withLightness(lighten ? 0.0 : 1.0).toColor();
    if (colorContrastRatio(oppositeExtreme, background) > preferredContrast) {
      lighten = !lighten;
    }
  }

  var low = lighten ? hsl.lightness : 0.0;
  var high = lighten ? 1.0 : hsl.lightness;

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
