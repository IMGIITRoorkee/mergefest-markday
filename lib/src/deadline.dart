import 'date_utils.dart';

/// Whether a deadline is still open on a future day, due later today, or past.
enum MarkdayDeadlineStatus {
  /// Still open, due one or more calendar days after today.
  upcoming,

  /// Still open, due later on the same calendar day.
  dueToday,

  /// The due time has been reached or has passed.
  passed,
}

/// The remaining-day state of a deadline relative to a reference instant.
class MarkdayDeadlineCountdown {
  const MarkdayDeadlineCountdown({
    required this.status,
    required this.daysLeft,
  });

  /// Whether the deadline is upcoming, due today, or passed.
  final MarkdayDeadlineStatus status;

  /// Whole calendar days left until the due date when [status] is
  /// [MarkdayDeadlineStatus.upcoming], or `0` for due today and passed.
  final int daysLeft;

  /// Whether the deadline has been reached or has passed.
  bool get isPassed => status == MarkdayDeadlineStatus.passed;

  @override
  bool operator ==(Object other) =>
      other is MarkdayDeadlineCountdown &&
      other.status == status &&
      other.daysLeft == daysLeft;

  @override
  int get hashCode => Object.hash(status, daysLeft);

  @override
  String toString() =>
      'MarkdayDeadlineCountdown(status: $status, daysLeft: $daysLeft)';
}

/// Text shown for deadline rows and countdown badges.
///
/// Flutter's Material localizations have no built-in translations for "Due",
/// "Due today", "days left", or "Closed", so apps can pass their own copy.
class MarkdayDeadlineLabels {
  const MarkdayDeadlineLabels({
    this.dueLabel = _defaultDueLabel,
    this.dueToday = 'Due today',
    this.daysLeft = _defaultDaysLeft,
    this.closed = 'Closed',
  });

  /// Formats a deadline's time in event rows, e.g. `'Due 11:59 PM'`.
  final String Function(String formattedTime) dueLabel;

  /// Shown in the agenda when an open deadline is due later today.
  final String dueToday;

  /// Formats the countdown for an open deadline due [days] calendar days
  /// after today (`days >= 1`), e.g. `'1 day left'` or `'2 days left'`.
  final String Function(int days) daysLeft;

  /// Shown in the agenda once a deadline has been reached or passed.
  final String closed;

  /// Formats [countdown] using these labels.
  String formatCountdown(MarkdayDeadlineCountdown countdown) =>
      switch (countdown.status) {
        MarkdayDeadlineStatus.upcoming => daysLeft(countdown.daysLeft),
        MarkdayDeadlineStatus.dueToday => dueToday,
        MarkdayDeadlineStatus.passed => closed,
      };
}

String _defaultDueLabel(String formattedTime) => 'Due $formattedTime';
String _defaultDaysLeft(int days) =>
    days == 1 ? '1 day left' : '$days days left';

/// Computes how long is left until [due] relative to [now] (defaults to
/// `DateTime.now()`).
///
/// - A deadline is [MarkdayDeadlineStatus.passed] as soon as [now] reaches or
///   passes [due] (`!due.isAfter(now)`).
/// - When both [due] and [now] are UTC they are compared in UTC; otherwise both
///   are converted to local time so calendar days match the user's clock.
/// - Calendar days are counted with UTC day numbers, so daylight saving shifts
///   cannot make the count off by one.
MarkdayDeadlineCountdown deadlineCountdown(
  DateTime due, {
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  if (!due.isAfter(reference)) {
    return const MarkdayDeadlineCountdown(
      status: MarkdayDeadlineStatus.passed,
      daysLeft: 0,
    );
  }

  final bothUtc = due.isUtc && reference.isUtc;
  final calendarDue = bothUtc ? due : due.toLocal();
  final calendarNow = bothUtc ? reference : reference.toLocal();
  final days = dayNumber(calendarDue) - dayNumber(calendarNow);

  if (days <= 0) {
    return const MarkdayDeadlineCountdown(
      status: MarkdayDeadlineStatus.dueToday,
      daysLeft: 0,
    );
  }
  return MarkdayDeadlineCountdown(
    status: MarkdayDeadlineStatus.upcoming,
    daysLeft: days,
  );
}
