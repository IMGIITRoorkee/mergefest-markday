import '../material.dart';

class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final DateTime month;

  /// A null callback disables its button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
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
          child: Text(
            localizations.formatMonthYear(month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          key: const Key('today_button'),
          icon: const Icon(Icons.today),
          // label: const Text('Today'),
          tooltip: "Today",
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
