import '../color_contrast.dart';
import '../date_utils.dart';
import '../day_change.dart';
import '../deadline.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';

/// The list of one day's events, by time of day.
class MarkdayDayEvents extends StatelessWidget {
  const MarkdayDayEvents({
    super.key,
    required this.day,
    required this.events,
    this.eventBuilder,
    this.onUrlTap,
    this.emptyState = const Text('Nothing on this day.'),
    this.allDayLabel = 'All day',
    this.deadlineLabels = const MarkdayDeadlineLabels(),
    this.showDeadlineCountdown = false,
    this.now,
  });

  final DateTime day;

  /// The events on [day]; they are not filtered by date.
  final List<MarkdayEvent> events;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

  /// Called when the user taps an event with a URL.
  ///
  /// The app decides how to open the URL. This package does not depend on
  /// a URL-launching plugin.
  final void Function(Uri url)? onUrlTap;

  /// Shown when [events] is empty.
  final Widget emptyState;

  /// Label shown for all-day events instead of a clock time.
  final String allDayLabel;

  /// Text used for deadline rows and countdown badges.
  final MarkdayDeadlineLabels deadlineLabels;

  /// Shows a countdown or "Closed" badge on deadline rows, and styles passed
  /// deadlines as closed. Off by default for standalone day lists; enabled by
  /// [MarkdayAgenda].
  final bool showDeadlineCountdown;

  /// Reference instant for deadline countdowns and closed state. Defaults to
  /// `DateTime.now()`.
  final DateTime? now;

  // A selection can contain the same series more than once. Match each row
  // to a distinct start, preferring the newest when repeats overlap.
  List<MarkdayOccurrence> _occurrences() {
    final remaining = <MarkdayEvent, List<MarkdayOccurrence>>{};
    return events.map((event) {
      if (event.recurrence != null) {
        final matches = remaining.putIfAbsent(
            event, () => overlappingOccurrences(event, day, day).toList());
        if (matches.isNotEmpty) return matches.removeLast();
      }
      return MarkdayOccurrence(event, event.date, event.date);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => DayOccurrenceList(
        day: day,
        occurrences: _occurrences(),
        onUrlTap: onUrlTap,
        emptyState: emptyState,
        allDayLabel: allDayLabel,
        deadlineLabels: deadlineLabels,
        showDeadlineCountdown: showDeadlineCountdown,
        now: now,
        itemBuilder: eventBuilder == null
            ? null
            : (context, item) => eventBuilder!(context, item.event),
      );
}

/// Shared by the day list and the agenda, which knows each actual start.
class DayOccurrenceList extends StatelessWidget {
  const DayOccurrenceList({
    super.key,
    required this.day,
    required this.occurrences,
    required this.itemBuilder,
    this.onUrlTap,
    this.emptyState = const SizedBox.shrink(),
    this.allDayLabel = 'All day',
    this.deadlineLabels = const MarkdayDeadlineLabels(),
    this.showDeadlineCountdown = false,
    this.now,
  });

  final DateTime day;
  final List<MarkdayOccurrence> occurrences;
  final Widget Function(BuildContext, MarkdayOccurrence)? itemBuilder;
  final void Function(Uri url)? onUrlTap;
  final Widget emptyState;
  final String allDayLabel;
  final MarkdayDeadlineLabels deadlineLabels;
  final bool showDeadlineCountdown;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final sorted = [...occurrences]..sort((a, b) {
        if (a.event.isAllDay != b.event.isAllDay) {
          return a.event.isAllDay ? -1 : 1;
        }
        return compareTimeOfDay(a.start, b.start);
      });
    final hasDeadline = sorted.any((item) => item.event.isDeadline);
    final referenceNow = showDeadlineCountdown ? (now ?? currentTime()) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.formatFullDate(day),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (sorted.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: emptyState),
        for (final item in sorted)
          itemBuilder?.call(context, item) ??
              _EventTile(
                item: item,
                day: day,
                onUrlTap: onUrlTap,
                allDayLabel: allDayLabel,
                alignWithDeadlines: hasDeadline,
                deadlineLabels: deadlineLabels,
                countdownNow: referenceNow,
              ),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.item,
    required this.day,
    this.onUrlTap,
    this.allDayLabel = 'All day',
    required this.alignWithDeadlines,
    required this.deadlineLabels,
    this.countdownNow,
  });

  final MarkdayOccurrence item;
  final DateTime day;
  final void Function(Uri url)? onUrlTap;
  final String allDayLabel;
  final bool alignWithDeadlines;
  final MarkdayDeadlineLabels deadlineLabels;
  final DateTime? countdownNow;

  static const double _leadingSlot = 18;

  /// The event's dates, like "Dec 21 – Dec 23", if it started before [day]
  /// and is still on; otherwise null.
  String? _dates(MaterialLocalizations localizations) {
    final start = item.start;
    final shown = dayNumber(day);
    if (dayNumber(start) >= shown) return null;
    final lastDay = lastCoveredDayNumber(start, item.end);
    if (lastDay < shown) return null;
    final last = dayFromNumber(lastDay);
    return '${localizations.formatShortMonthDay(start)} – '
        '${localizations.formatShortMonthDay(last)}';
  }

  String _timeLabel(
    MaterialLocalizations localizations, {
    required bool alwaysUse24HourFormat,
  }) {
    if (item.event.isAllDay) {
      final start = item.start;
      final lastDay = lastCoveredDayNumber(start, item.end);
      if (lastDay == dayNumber(start)) return allDayLabel;
      final last = dayFromNumber(lastDay);
      return '$allDayLabel · ${localizations.formatShortMonthDay(start)} – '
          '${localizations.formatShortMonthDay(last)}';
    }
    final ongoing = _dates(localizations);
    if (ongoing != null) return ongoing;

    String formatTime(DateTime time) => localizations.formatTimeOfDay(
          TimeOfDay.fromDateTime(time),
          alwaysUse24HourFormat: alwaysUse24HourFormat,
        );

    final start = item.start;
    final startTime = formatTime(start);
    final end = item.end;
    if (end == null || !end.isAfter(start)) return startTime;

    final lastDay = lastCoveredDayNumber(start, end);
    if (lastDay == dayNumber(start)) {
      if (isMidnight(start) && isMidnight(end)) {
        return localizations.formatShortMonthDay(start);
      }
      return '$startTime – ${formatTime(end)}';
    }

    final last = dayFromNumber(lastDay);
    if (isMidnight(end)) {
      if (isMidnight(start)) {
        return '${localizations.formatShortMonthDay(start)} – '
            '${localizations.formatShortMonthDay(last)}';
      }
      return '$startTime – ${localizations.formatShortMonthDay(last)}';
    }

    return '$startTime – ${localizations.formatShortMonthDay(end)}, '
        '${formatTime(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final event = item.event;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final use24HourFormat = MediaQuery.alwaysUse24HourFormatOf(context);
    final hasLink = event.url != null && onUrlTap != null;

    if (!event.isDeadline) {
      final time = _timeLabel(
        localizations,
        alwaysUse24HourFormat: use24HourFormat,
      );
      final dot = CircleAvatar(
        radius: 6,
        backgroundColor: ensureVisibleColor(
          event.color ?? colors.primary,
          colors.surface,
        ),
      );
      return ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: hasLink ? () => onUrlTap!(event.url!) : null,
        trailing: hasLink
            ? const Tooltip(
                message: 'Event link',
                child: Icon(Icons.link),
              )
            : null,
        leading: alignWithDeadlines
            ? SizedBox.square(
                dimension: _leadingSlot,
                child: Center(child: dot),
              )
            : dot,
        title: Text(event.title),
        subtitle: Text(
          [time, if (event.description != null) event.description!].join(' · '),
        ),
      );
    }

    final due = item.start;
    final countdown =
        countdownNow == null ? null : deadlineCountdown(due, now: countdownNow);
    final isClosed = countdown?.isPassed ?? false;
    final accent = ensureVisibleColor(
      event.color ?? colors.primary,
      colors.surface,
    );
    final markerColor = isClosed ? colors.onSurfaceVariant : accent;
    final formattedTime = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(due),
      alwaysUse24HourFormat: use24HourFormat,
    );
    final dueText = deadlineLabels.dueLabel(formattedTime);
    final subtitleText = [
      dueText,
      if (event.description != null) event.description!,
    ].join(' · ');

    final closedTitleColor = ensureVisibleColor(
      colors.onSurface.withAlpha(166),
      colors.surface,
      minContrast: 4.5,
    );
    final closedSubtitleColor = ensureVisibleColor(
      colors.onSurfaceVariant.withAlpha(204),
      colors.surface,
      minContrast: 4.5,
    );
    final titleStyle = isClosed
        ? TextStyle(
            color: closedTitleColor,
            decoration: TextDecoration.lineThrough,
            decorationColor: closedTitleColor,
          )
        : const TextStyle(fontWeight: FontWeight.w500);
    final subtitleStyle =
        isClosed ? TextStyle(color: closedSubtitleColor) : null;
    Widget? trailing;
    if (hasLink && countdown != null) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DeadlineBadge(
            countdown: countdown,
            label: deadlineLabels.formatCountdown(countdown),
            accentColor: accent,
          ),
          const SizedBox(width: 8),
          const Tooltip(
            message: 'Event link',
            child: Icon(Icons.link),
          ),
        ],
      );
    } else if (countdown != null) {
      trailing = _DeadlineBadge(
        countdown: countdown,
        label: deadlineLabels.formatCountdown(countdown),
        accentColor: accent,
      );
    } else if (hasLink) {
      trailing = const Tooltip(
        message: 'Event link',
        child: Icon(Icons.link),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: hasLink ? () => onUrlTap!(event.url!) : null,
      leading: SizedBox.square(
        dimension: _leadingSlot,
        child: Center(
          child: Icon(
            isClosed ? Icons.flag_outlined : Icons.flag_rounded,
            size: _leadingSlot,
            color: markerColor,
          ),
        ),
      ),
      title: Text(event.title, style: titleStyle),
      subtitle: Text(subtitleText, style: subtitleStyle),
      trailing: trailing,
    );
  }
}

class _DeadlineBadge extends StatelessWidget {
  const _DeadlineBadge({
    required this.countdown,
    required this.label,
    required this.accentColor,
  });
  final MarkdayDeadlineCountdown countdown;
  final String label;
  final Color accentColor;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final Color background;
    final Color foreground;
    Border? border;
    switch (countdown.status) {
      case MarkdayDeadlineStatus.passed:
        background = colors.surfaceContainerHighest;
        foreground = colors.onSurfaceVariant;
      case MarkdayDeadlineStatus.dueToday:
        background = colors.errorContainer;
        foreground = colors.onErrorContainer;
      case MarkdayDeadlineStatus.upcoming:
        background = Color.alphaBlend(
          accentColor.withAlpha(28),
          colors.surface,
        );
        foreground = ensureVisibleColor(
          accentColor,
          background,
          minContrast: 4.5,
        );
        border = Border.all(color: accentColor.withAlpha(90));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        border: border,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
