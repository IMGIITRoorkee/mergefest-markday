import 'dart:async';

import 'package:flutter/widgets.dart';

import 'date_utils.dart';

/// The time now. Only tests change this, as they can't wait for midnight.
DateTime Function() currentTime = DateTime.now;

/// Rebuilds a widget when the day changes while it's on screen.
///
/// It looks at the clock at midnight, and every minute until then. A single
/// timer until midnight would be late after the phone or laptop has slept, and
/// wouldn't notice a change of the device's date or time zone.
mixin RebuildOnNewDay<T extends StatefulWidget> on State<T> {
  static const _longestWait = Duration(minutes: 1);
  static const _minWait = Duration(milliseconds: 1);

  late DateTime _day;
  DateTime? _scheduledTarget;
  DateTime? _lastChecked;
  late Timer _dayTimer;

  @override
  void initState() {
    super.initState();
    _day = dateOnly(currentTime());
    _waitForNewDay();
  }

  /// Called just before the rebuild, for a widget that keeps today's date.
  @protected
  void onNewDay() {}

  /// Optional instant after [now] when this widget should rebuild even if the
  /// calendar day has not changed (for example, when a deadline becomes due).
  @protected
  DateTime? nextRebuildTime(DateTime now) => null;

  /// Re-evaluates [nextRebuildTime] when inputs change so a newly added
  /// sub-day transition fires on time without waiting for the next tick.
  @protected
  void rescheduleRebuildTimer() {
    if (!mounted) return;
    final target = nextRebuildTime(currentTime());
    if (target == _scheduledTarget) return;
    _dayTimer.cancel();
    _waitForNewDay();
  }

  void _waitForNewDay() {
    final now = currentTime();
    _lastChecked = now;
    final untilMidnight =
        DateTime(now.year, now.month, now.day + 1).difference(now);
    var wait = untilMidnight < _longestWait ? untilMidnight : _longestWait;
    final target = nextRebuildTime(now);
    _scheduledTarget = target;
    if (target != null) {
      final untilTarget = target.difference(now);
      if (untilTarget < wait) wait = untilTarget;
    }
    if (wait <= Duration.zero) wait = _minWait;
    _dayTimer = Timer(wait, () {
      if (!mounted) return;
      final current = currentTime();
      final today = dateOnly(current);
      final dayChanged = today != _day;
      final targetReached =
          _scheduledTarget != null && !_scheduledTarget!.isAfter(current);
      final clockMovedBack =
          _lastChecked != null && current.isBefore(_lastChecked!);
      if (dayChanged || targetReached || clockMovedBack) {
        setState(() {
          if (dayChanged) {
            _day = today;
            onNewDay();
          }
        });
      }
      _waitForNewDay();
    });
  }

  @override
  void dispose() {
    _dayTimer.cancel();
    super.dispose();
  }
}
