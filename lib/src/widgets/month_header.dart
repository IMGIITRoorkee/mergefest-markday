import '../material.dart';

class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    this.onMonthTap,
    required this.onToday,
  });

  final DateTime month;

  /// A null callback disables its button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onMonthTap;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: localizations.previousMonthTooltip,
          onPressed: onPrevious,
        ),
        Expanded(
          child: InkWell(
            onTap: onMonthTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 8,
              ),
              child: Text(
                localizations.formatMonthYear(month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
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
          tooltip: localizations.nextMonthTooltip,
          onPressed: onNext,
        ),
      ],
    );
  }
}
