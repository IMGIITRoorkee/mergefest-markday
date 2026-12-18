import '../material.dart';
import 'package:intl/intl.dart';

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
  int _slideDirection = 1;
  bool _showingYears = false;
  double _arrowTurns = 0;

  @override
  void initState() {
    super.initState();
    _year = widget.initialMonth.year;
  }

  int get _yearRangeStart {
    if (_year <= 8) return 1;

    return 9 + ((_year - 9) ~/ 12) * 12;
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
                    _year = _yearRangeStart - 1;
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
                    _year = _yearRangeEnd + 1;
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
        final isSelected = year == widget.initialMonth.year;

        return InkWell(
          onTap: enabled
              ? () {
                  setState(() {
                    _year = year;
                    _showingYears = false;
                    _slideDirection = 1;
                  });
                }
              : null,
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? colors.primary : colors.outlineVariant,
                  width: isSelected ? 2 : 1,
                ),
                color: isSelected ? colors.primaryContainer : null,
              ),
              alignment: Alignment.center,
              child: Text(
                '$year',
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: enabled
                      ? (isSelected
                          ? colors.onPrimaryContainer
                          : colors.onSurface)
                      : colors.onSurface.withValues(alpha: 0.38),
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
    final locale = Localizations.localeOf(context).toString();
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

    return AlertDialog(
      alignment: Alignment.bottomCenter,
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
                                _year == widget.initialMonth.year &&
                                    month == widget.initialMonth.month;

                            return Center(
                              child: InkWell(
                                onTap: enabled
                                    ? () => Navigator.of(context).pop(date)
                                    : null,
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected
                                        ? colors.primaryContainer
                                        : null,
                                    border: Border.all(
                                      color: isSelected
                                          ? colors.primary
                                          : colors.outlineVariant,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    DateFormat.MMM(locale).format(date),
                                    style: TextStyle(
                                      color: !enabled
                                          ? colors.onSurface
                                              .withValues(alpha: 0.38)
                                          : isSelected
                                              ? colors.onPrimaryContainer
                                              : colors.onSurface,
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
