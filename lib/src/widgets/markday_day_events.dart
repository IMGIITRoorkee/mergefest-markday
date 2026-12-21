import '../color_contrast.dart';
import '../date_utils.dart';
import '../deadline.dart';
import '../markday_event.dart';
import '../material.dart';

/// The list of one day's events, by time of day.
class MarkdayDayEvents extends StatelessWidget {
  const MarkdayDayEvents({
    super.key,
    required this.day,
    required this.events,
    this.eventBuilder,
    this.emptyState = const Text('Nothing on this day.'),
    this.deadlineLabels = const MarkdayDeadlineLabels(),
    this.showDeadlineCountdown = false,
    this.now,
  });

  final DateTime day;

  /// The events on [day]; they are not filtered by date.
  final List<MarkdayEvent> events;

  /// Replaces the default row for each event.
  final Widget Function(BuildContext context, MarkdayEvent event)? eventBuilder;

  /// Shown when [events] is empty.
  final Widget emptyState;

  /// Text used for deadline rows and countdown badges.
  final MarkdayDeadlineLabels deadlineLabels;

  /// Shows a countdown or "Closed" badge on deadline rows, and styles passed
  /// deadlines as closed. Off by default for standalone day lists; enabled by
  /// [MarkdayAgenda].
  final bool showDeadlineCountdown;

  /// Reference instant for deadline countdowns and closed state. Defaults to
  /// `DateTime.now()`.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    // Not by the full date, as a recurring event keeps the date it started on.
    final sorted = [...events]
      ..sort((a, b) => compareTimeOfDay(a.date, b.date));
    final hasDeadline = sorted.any((event) => event.isDeadline);
    final referenceNow = showDeadlineCountdown ? (now ?? DateTime.now()) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.formatFullDate(day),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (sorted.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: emptyState),
        for (final event in sorted)
          eventBuilder?.call(context, event) ??
              _EventTile(
                event: event,
                day: day,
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
    required this.event,
    required this.day,
    required this.alignWithDeadlines,
    required this.deadlineLabels,
    this.countdownNow,
  });

  final MarkdayEvent event;
  final DateTime day;
  final bool alignWithDeadlines;
  final MarkdayDeadlineLabels deadlineLabels;
  final DateTime? countdownNow;

  static const double _leadingSlot = 18;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);

    if (!event.isDeadline) {
      final time =
          localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.date));
      final dot = CircleAvatar(
        radius: 6,
        backgroundColor: ensureVisibleColor(
          event.color ?? colors.primary,
          colors.surface,
        ),
      );
      return ListTile(
        contentPadding: EdgeInsets.zero,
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

    final due =
        event.recurrence == null ? event.date : atTimeOf(event.date, day);
    final countdown =
        countdownNow == null ? null : deadlineCountdown(due, now: countdownNow);
    final isClosed = countdown?.isPassed ?? false;
    final accent = ensureVisibleColor(
      event.color ?? colors.primary,
      colors.surface,
    );
    final markerColor = isClosed ? colors.onSurfaceVariant : accent;
    final formattedTime = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(event.date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final dueText = deadlineLabels.dueLabel(formattedTime);
    final subtitleText = [
      dueText,
      if (event.description != null) event.description!,
    ].join(' · ');

    final titleStyle = isClosed
        ? TextStyle(
            color: colors.onSurface.withAlpha(140),
            decoration: TextDecoration.lineThrough,
            decorationColor: colors.onSurface.withAlpha(140),
          )
        : const TextStyle(fontWeight: FontWeight.w500);
    final subtitleStyle = isClosed
        ? TextStyle(color: colors.onSurfaceVariant.withAlpha(166))
        : null;

    return ListTile(
      contentPadding: EdgeInsets.zero,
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
      trailing: countdown == null
          ? null
          : _DeadlineBadge(
              countdown: countdown,
              label: deadlineLabels.formatCountdown(countdown),
              accentColor: accent,
            ),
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
