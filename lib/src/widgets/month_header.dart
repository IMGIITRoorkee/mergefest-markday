import '../material.dart';

class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    this.weekStart,
    required this.onPrevious,
    required this.onNext,
    this.onMonthTap,
    required this.onToday,
  });

  final DateTime month;
  final DateTime? weekStart;

  /// A null callback disables its button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onMonthTap;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final start = weekStart;
    var title = localizations.formatMonthYear(month);
    if (start != null) {
      final end = DateTime(start.year, start.month, start.day + 6);
      if (start.month != end.month) {
        title =
            '${localizations.formatMonthYear(start)} – ${localizations.formatMonthYear(end)}';
      }
    }

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: start == null
              ? localizations.previousMonthTooltip
              : localizations.previousPageTooltip,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Semantics(
            button: true,
            enabled: onMonthTap != null,
            hint: 'Choose month and year',
            child: InkWell(
              onTap: onMonthTap,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: const Key('today_button'),
          icon: const Icon(Icons.today),
          tooltip: localizations.currentDateLabel,
          onPressed: onToday,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: start == null
              ? localizations.nextMonthTooltip
              : localizations.nextPageTooltip,
          onPressed: onNext,
        ),
      ],
    );
  }
}
