import '../material.dart';

/// A dialog for choosing a month and year.
class MonthYearPicker extends StatefulWidget {
  const MonthYearPicker({
    super.key,
    required this.initialMonth,
    required this.isMonthEnabled,
  });

  final DateTime initialMonth;
  final bool Function(DateTime month) isMonthEnabled;

  @override
  State<MonthYearPicker> createState() => _MonthYearPickerState();
}

class _MonthYearPickerState extends State<MonthYearPicker> {
  late int _year;
  late int _yearRangeAnchor;
  int _slideDirection = 1;
  bool _showingYears = false;
  double _arrowTurns = 0;

  @override
  void initState() {
    super.initState();
    _year = widget.initialMonth.year;
    _yearRangeAnchor = widget.initialMonth.year;
  }

  int get _yearRangeStart {
    if (_yearRangeAnchor <= 8) return 1;

    return 9 + ((_yearRangeAnchor - 9) ~/ 12) * 12;
  }

  int get _yearRangeEnd =>
      (_yearRangeStart == 1 ? 8 : _yearRangeStart + 11).clamp(1, 9999).toInt();

  int get _yearRangeCount => _yearRangeEnd - _yearRangeStart + 1;

  bool _hasSelectableMonthInYear(int year) {
    for (var month = 1; month <= 12; month++) {
      if (widget.isMonthEnabled(DateTime(year, month))) {
        return true;
      }
    }

    return false;
  }

  Widget _buildModeArrow() {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: _arrowTurns == 0 ? 0.5 : 0,
        end: _arrowTurns,
      ),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      builder: (context, turns, child) {
        return Transform.rotate(
          angle: turns * 2 * 3.141592653589793,
          child: child,
        );
      },
      child: const Icon(
        Icons.arrow_drop_down,
        size: 24,
      ),
    );
  }

  Widget _buildYearNavigation(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous 12 years',
          constraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          padding: EdgeInsets.zero,
          onPressed: _yearRangeStart > 1
              ? () {
                  setState(() {
                    _slideDirection = -1;
                    _yearRangeAnchor = _yearRangeStart - 1;
                  });
                }
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _arrowTurns = 0;
                    _showingYears = false;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_yearRangeStart – $_yearRangeEnd',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(width: 4),
                      _buildModeArrow(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next 12 years',
          constraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          padding: EdgeInsets.zero,
          onPressed: _yearRangeEnd < 9999
              ? () {
                  setState(() {
                    _slideDirection = 1;
                    _yearRangeAnchor = _yearRangeEnd + 1;
                  });
                }
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _buildYearGrid(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return GridView.builder(
      key: ValueKey<int>(_yearRangeStart),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 64,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: _yearRangeCount,
      itemBuilder: (context, index) {
        final year = _yearRangeStart + index;
        final enabled = _hasSelectableMonthInYear(year);
        final isSelected = year == _year;

        return Center(
          child: Semantics(
            button: true,
            enabled: enabled,
            selected: isSelected,
            inMutuallyExclusiveGroup: true,
            label: '$year',
            onTap: enabled
                ? () {
                    setState(() {
                      _year = year;
                      _yearRangeAnchor = year;
                      _showingYears = false;
                      _slideDirection = 1;
                    });
                  }
                : null,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: enabled
                    ? () {
                        setState(() {
                          _year = year;
                          _yearRangeAnchor = year;
                          _showingYears = false;
                          _slideDirection = 1;
                        });
                      }
                    : null,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 64,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isSelected ? colors.primaryContainer : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$year',
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: enabled
                          ? (isSelected
                              ? colors.onPrimaryContainer
                              : colors.onSurface)
                          : colors.onSurface.withAlpha(97),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    Widget slideTransition(Widget child, Animation<double> animation) {
      return AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final isOutgoing = animation.status == AnimationStatus.reverse ||
              animation.status == AnimationStatus.dismissed;

          final direction = isOutgoing ? -_slideDirection : _slideDirection;

          final offset = direction * (1 - animation.value);

          return FractionalTranslation(
            translation: Offset(offset, 0),
            child: child,
          );
        },
        child: child,
      );
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = (screenWidth - 56).clamp(0.0, 420.0).toDouble();
    final headerDate = DateTime(_year, widget.initialMonth.month);
    final headerEnabled = widget.isMonthEnabled(headerDate);
    final headerLabel = localizations.formatMonthYear(headerDate);

    return AlertDialog(
      alignment: Alignment.center,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 24,
      ),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
      content: SizedBox(
        width: dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              enabled: headerEnabled,
              label: headerLabel,
              onTap: headerEnabled
                  ? () => Navigator.of(context).pop(headerDate)
                  : null,
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: headerEnabled
                      ? () => Navigator.of(context).pop(headerDate)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      headerLabel,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: headerEnabled
                                ? colors.onPrimary
                                : colors.onPrimary.withAlpha(97),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_showingYears)
              _buildYearNavigation(context)
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Previous year',
                    onPressed: _year > 1
                        ? () {
                            setState(() {
                              _slideDirection = -1;
                              _year--;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _arrowTurns = 0.5;
                        _showingYears = true;
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_year',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(width: 6),
                          _buildModeArrow(),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next year',
                    onPressed: _year < 9999
                        ? () {
                            setState(() {
                              _slideDirection = 1;
                              _year++;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 208,
              child: ClipRect(
                child: _showingYears
                    ? AnimatedSwitcher(
                        key: const ValueKey('year-mode'),
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: slideTransition,
                        child: _buildYearGrid(context),
                      )
                    : AnimatedSwitcher(
                        key: const ValueKey('month-mode'),
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: slideTransition,
                        child: GridView.builder(
                          key: ValueKey<String>('months-$_year'),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisExtent: 64,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemCount: 12,
                          itemBuilder: (context, index) {
                            final month = index + 1;
                            final date = DateTime(_year, month);

                            final enabled = widget.isMonthEnabled(date);

                            final isSelected =
                                month == widget.initialMonth.month &&
                                    _year == widget.initialMonth.year;

                            const monthLabels = [
                              'Jan',
                              'Feb',
                              'Mar',
                              'Apr',
                              'May',
                              'Jun',
                              'Jul',
                              'Aug',
                              'Sep',
                              'Oct',
                              'Nov',
                              'Dec',
                            ];

                            final monthLabel = monthLabels[index];
                            final semanticLabel =
                                localizations.formatMonthYear(date);

                            return Center(
                              child: Semantics(
                                button: true,
                                enabled: enabled,
                                selected: isSelected,
                                inMutuallyExclusiveGroup: true,
                                label: semanticLabel,
                                onTap: enabled
                                    ? () => Navigator.of(context).pop(date)
                                    : null,
                                child: ExcludeSemantics(
                                  child: InkWell(
                                    onTap: enabled
                                        ? () => Navigator.of(context).pop(date)
                                        : null,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      width: 64,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? colors.primaryContainer
                                            : null,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        monthLabel,
                                        style: TextStyle(
                                          color: !enabled
                                              ? colors.onSurface.withAlpha(97)
                                              : isSelected
                                                  ? colors.onPrimaryContainer
                                                  : colors.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
