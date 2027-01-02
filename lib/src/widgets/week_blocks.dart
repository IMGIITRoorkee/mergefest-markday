// ignore_for_file: deprecated_member_use
import '../color_contrast.dart';
import '../date_utils.dart';
import '../deadline.dart';
import '../material.dart';
import '../week_layout.dart';

/// The block for one event on one day of the week view.
class WeekEventBlock extends StatelessWidget {
  const WeekEventBlock({
    super.key,
    required this.segment,
    this.onTap,
    this.deadlineLabels = const MarkdayDeadlineLabels(),
  });

  final WeekSegment segment;
  final VoidCallback? onTap;
  final MarkdayDeadlineLabels deadlineLabels;

  static const double _padding = 2;

  /// Narrower than this, a title would be an ellipsis and nothing else.
  static const double _minTitleWidth = 24;

  static const double _fontSize = 10;
  static const double _lineHeight = 1.1;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = ensureVisibleColor(
      segment.event.color ?? colors.primary,
      colors.surface,
    );
    final effectiveBg =
        color.opacity < 1.0 ? Color.alphaBlend(color, colors.surface) : color;
    final isDark =
        ThemeData.estimateBrightnessForColor(effectiveBg) == Brightness.dark;
    final candidateText =
        isDark ? const Color(0xFFFAFAFA) : const Color(0xFF1A1A1A);
    final textColor =
        ensureVisibleColor(candidateText, effectiveBg, minContrast: 4.5);
    final textHeight =
        MediaQuery.textScalerOf(context).scale(_fontSize) * _lineHeight;

    const radius = Radius.circular(4);
    final borderRadius = BorderRadius.vertical(
      top: segment.continuesFromPrevious ? Radius.zero : radius,
      bottom: segment.continuesToNext ? Radius.zero : radius,
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: segmentLabel(context, segment, deadlineLabels: deadlineLabels),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: color,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxHeight < textHeight ||
                  constraints.maxWidth < _minTitleWidth) {
                return const SizedBox.expand();
              }
              return Container(
                alignment: AlignmentDirectional.topStart,
                padding: EdgeInsets.symmetric(
                  horizontal: _padding,
                  vertical: constraints.maxHeight >= textHeight + 2 * _padding
                      ? _padding
                      : 0,
                ),
                child: segment.event.isDeadline &&
                        constraints.maxWidth >= _minTitleWidth + 12
                    ? Row(
                        children: [
                          Icon(
                            Icons.flag_rounded,
                            size: _fontSize,
                            color: textColor,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              segment.event.title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: _fontSize,
                                height: _lineHeight,
                                fontWeight: FontWeight.w500,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Text(
                        segment.event.title,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _fontSize,
                          height: _lineHeight,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The "+N" for events there was no room for.
class WeekMoreBlock extends StatelessWidget {
  const WeekMoreBlock({
    super.key,
    required this.more,
    this.onTap,
    this.deadlineLabels = const MarkdayDeadlineLabels(),
  });

  final MoreBlock more;
  final VoidCallback? onTap;
  final MarkdayDeadlineLabels deadlineLabels;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count =
        MaterialLocalizations.of(context).formatDecimal(more.hidden.length);
    final borderRadius = BorderRadius.circular(4);

    return Semantics(
      container: true,
      button: onTap != null,
      label: [
        '+$count',
        for (final segment in more.hidden)
          segmentLabel(context, segment, deadlineLabels: deadlineLabels),
      ].join('\n'),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.secondaryContainer,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '+$count',
                // Otherwise the plus ends up after the number in Arabic.
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: colors.onSecondaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the current time across today.
class NowLine extends StatelessWidget {
  const NowLine({super.key});

  static const double height = 8;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;

    return Row(
      children: [
        Container(
          width: height,
          height: height,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Expanded(child: Container(height: 2, color: color)),
      ],
    );
  }
}

/// What a screen reader says for [segment]: the title and when it happens,
/// with the dates too if it's on more than one day.
String segmentLabel(
  BuildContext context,
  WeekSegment segment, {
  MarkdayDeadlineLabels deadlineLabels = const MarkdayDeadlineLabels(),
}) =>
    eventLabel(
      context,
      segment.event.title,
      segment.occurrenceStart,
      segment.occurrenceEnd,
      withDates: segment.continuesFromPrevious || segment.continuesToNext,
      isDeadline: segment.event.isDeadline,
      deadlineLabels: deadlineLabels,
    );

/// What a screen reader says for an event called [title] from [start] to
/// [end]: the times, and the dates too if [withDates].
String eventLabel(
  BuildContext context,
  String title,
  DateTime start,
  DateTime? end, {
  required bool withDates,
  bool isDeadline = false,
  bool isAllDay = false,
  String allDayLabel = 'All day',
  MarkdayDeadlineLabels deadlineLabels = const MarkdayDeadlineLabels(),
}) {
  final localizations = MaterialLocalizations.of(context);
  String time(DateTime date) => localizations.formatTimeOfDay(
        TimeOfDay.fromDateTime(date),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  final String when;
  if (isDeadline) {
    when = deadlineLabels.dueLabel(time(start));
  } else if (isAllDay) {
    final lastDay = lastCoveredDayNumber(start, end);
    if (lastDay == dayNumber(start)) {
      when = allDayLabel;
    } else {
      final last = dayFromNumber(lastDay);
      when =
          '$allDayLabel, ${localizations.formatMediumDate(start)} – ${localizations.formatMediumDate(last)}';
    }
  } else if (end == null) {
    when = time(start);
  } else if (withDates) {
    when = '${localizations.formatMediumDate(start)} ${time(start)} – '
        '${localizations.formatMediumDate(end)} ${time(end)}';
  } else {
    when = '${time(start)} – ${time(end)}';
  }
  return '$title, $when';
}
