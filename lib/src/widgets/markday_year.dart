import 'dart:math';

import '../color_contrast.dart';
import '../date_utils.dart';
import '../markday_event.dart';
import '../material.dart';
import '../recurrence.dart';

/// A year calendar that shows all twelve months as compact grids, marking days
/// that have events and highlighting today.
class MarkdayYear extends StatefulWidget {
  const MarkdayYear({
    super.key,
    this.events = const [],
    this.initialYear,
    this.onMonthSelected,
    this.firstDayOfWeek = DateTime.monday,
    this.highlightWeekends = true,
    this.padding,
    this.today,
  }) : assert(
          firstDayOfWeek >= DateTime.monday &&
              firstDayOfWeek <= DateTime.sunday,
          'firstDayOfWeek must be from DateTime.monday (1) to DateTime.sunday (7)',
        );

  /// Events whose dates are marked across the year, including multi-day and
  /// recurring events.
  final List<MarkdayEvent> events;

  /// The year shown first. Defaults to the current year.
  final int? initialYear;

  /// Called with the first day of the tapped month (`DateTime(year, month)`).
  final ValueChanged<DateTime>? onMonthSelected;

  /// The day each week starts on, from [DateTime.monday] to
  /// [DateTime.sunday]. Defaults to Monday.
  final int firstDayOfWeek;

  /// Colours Saturday and Sunday with the theme's error colour.
  final bool highlightWeekends;

  /// Optional padding around the year view.
  final EdgeInsetsGeometry? padding;

  /// Overrides today's date (useful in tests). Defaults to [DateTime.now].
  final DateTime? today;

  @override
  State<MarkdayYear> createState() => _MarkdayYearState();
}

class _MarkdayYearState extends State<MarkdayYear> {
  late int _year;

  DateTime get _today => dateOnly(widget.today ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear ?? _today.year;
  }

  /// Maps each day number in [_year] that has at least one event to its
  /// marker color (null means fall back to the theme's primary color).
  Map<int, Color?> _markedDaysForYear(int year) {
    final yearStart = DateTime(year, 1, 1);
    final yearEnd = DateTime(year, 12, 31);
    final firstDayNum = dayNumber(yearStart);
    final lastDayNum = dayNumber(yearEnd);
    final marked = <int, Color?>{};

    for (final event in widget.events) {
      final extraDays = eventSpanDays(event.date, event.end) - 1;
      final queryFirst =
          extraDays > 0 ? dayFromNumber(firstDayNum - extraDays) : yearStart;

      for (final occurrence in occurrencesBetween(event, queryFirst, yearEnd)) {
        final occStart = dayNumber(occurrence);
        final occEnd = occStart + extraDays;
        if (occEnd < firstDayNum || occStart > lastDayNum) continue;

        final from = max(firstDayNum, occStart);
        final to = min(lastDayNum, occEnd);
        for (var d = from; d <= to; d++) {
          marked.putIfAbsent(d, () => event.color);
        }
      }
    }

    return marked;
  }

  int _columnsForWidth(double width) {
    if (width >= 760) return 4;
    if (width >= 480) return 3;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final today = _today;
    final markedDays = _markedDaysForYear(_year);
    final months = [for (var m = 1; m <= 12; m++) DateTime(_year, m)];

    return LayoutBuilder(
      builder: (context, constraints) {
        final resolvedPadding = widget.padding?.resolve(
              Directionality.of(context),
            ) ??
            const EdgeInsets.all(12);
        final contentWidth = max(
          0.0,
          constraints.maxWidth - resolvedPadding.horizontal,
        );
        final columns = _columnsForWidth(contentWidth);
        const spacing = 12.0;

        final rows = <List<DateTime>>[
          for (var i = 0; i < months.length; i += columns)
            months.sublist(i, min(i + columns, months.length)),
        ];

        return ListView(
          padding: resolvedPadding,
          children: [
            _YearHeader(
              year: _year,
              onPrevious: () => setState(() => _year--),
              onNext: () => setState(() => _year++),
              onToday: _year != today.year
                  ? () => setState(() => _year = today.year)
                  : null,
            ),
            const SizedBox(height: 8),
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: spacing),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: spacing),
                    Expanded(
                      child: c < rows[r].length
                          ? _MiniMonthCard(
                              month: rows[r][c],
                              today: today,
                              markedDays: markedDays,
                              firstDayOfWeek: widget.firstDayOfWeek,
                              highlightWeekends: widget.highlightWeekends,
                              onTap: widget.onMonthSelected == null
                                  ? null
                                  : () => widget.onMonthSelected!(rows[r][c]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _YearHeader extends StatelessWidget {
  const _YearHeader({
    required this.year,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final int year;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final label = localizations.formatYear(DateTime(year));

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Previous year',
          onPressed: onPrevious,
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        IconButton(
          key: const Key('year_today_button'),
          icon: const Icon(Icons.today),
          tooltip: localizations.currentDateLabel,
          onPressed: onToday,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Next year',
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _MiniMonthCard extends StatelessWidget {
  const _MiniMonthCard({
    required this.month,
    required this.today,
    required this.markedDays,
    required this.firstDayOfWeek,
    required this.highlightWeekends,
    required this.onTap,
  });

  final DateTime month;
  final DateTime today;
  final Map<int, Color?> markedDays;
  final int firstDayOfWeek;
  final bool highlightWeekends;
  final VoidCallback? onTap;

  String _monthTitle(MaterialLocalizations localizations) {
    final full = localizations.formatMonthYear(month);
    final yearText = localizations.formatYear(month);
    final trimmed = full.replaceFirst(yearText, '').trim();
    return trimmed.isEmpty ? full : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = _monthTitle(localizations);
    final isCurrentMonth =
        month.year == today.year && month.month == today.month;

    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingDays = (month.weekday - firstDayOfWeek) % 7;
    final weekdays = [
      for (var i = 0; i < 7; i++) (firstDayOfWeek - 1 + i) % 7 + 1,
    ];
    final narrowWeekdays = localizations.narrowWeekdays;

    return Semantics(
      button: onTap != null,
      label: localizations.formatMonthYear(month),
      child: Material(
        key: ValueKey('markday_year_month_${month.year}_${month.month}'),
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isCurrentMonth ? colors.primary : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isCurrentMonth ? colors.primary : colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (final weekday in weekdays)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            narrowWeekdays[weekday % 7],
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 9,
                              color: highlightWeekends &&
                                      (weekday == DateTime.saturday ||
                                          weekday == DateTime.sunday)
                                  ? colors.error
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                for (var week = 0; week < 6; week++)
                  Row(
                    children: [
                      for (var col = 0; col < 7; col++)
                        Expanded(
                          child: _buildDayCell(
                            context,
                            localizations,
                            colors,
                            dayIndex: week * 7 + col - leadingDays + 1,
                            daysInMonth: daysInMonth,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(
    BuildContext context,
    MaterialLocalizations localizations,
    ColorScheme colors, {
    required int dayIndex,
    required int daysInMonth,
  }) {
    const cellHeight = 22.0;
    if (dayIndex < 1 || dayIndex > daysInMonth) {
      return const SizedBox(height: cellHeight);
    }

    final day = DateTime(month.year, month.month, dayIndex);
    final isToday = isSameDay(day, today);
    final keyDay = dayNumber(day);
    final hasEvent = markedDays.containsKey(keyDay);
    final dotColor = hasEvent
        ? ensureVisibleColor(
            markedDays[keyDay] ?? colors.primary,
            colors.surfaceContainerLow,
          )
        : null;
    final isWeekend = highlightWeekends &&
        (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday);

    final textColor = isToday
        ? colors.onPrimary
        : isWeekend
            ? colors.error
            : colors.onSurface;

    return SizedBox(
      height: cellHeight,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            key: isToday
                ? ValueKey(
                    'markday_year_today_${day.year}_${day.month}_${day.day}')
                : null,
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  )
                : null,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                localizations.formatDecimal(day.day),
                style: TextStyle(
                  fontSize: 10,
                  height: 1.0,
                  color: textColor,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
          const SizedBox(height: 1),
          SizedBox(
            height: 4,
            child: hasEvent
                ? Container(
                    key: ValueKey(
                      'markday_year_mark_${day.year}_${day.month}_${day.day}',
                    ),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
