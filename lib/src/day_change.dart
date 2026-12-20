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

  late DateTime _day;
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

  void _waitForNewDay() {
    final now = currentTime();
    final untilMidnight =
        DateTime(now.year, now.month, now.day + 1).difference(now);
    _dayTimer = Timer(
      untilMidnight < _longestWait ? untilMidnight : _longestWait,
      () {
        final today = dateOnly(currentTime());
        if (today != _day) {
          setState(() {
            _day = today;
            onNewDay();
          });
        }
        _waitForNewDay();
      },
    );
  }

  @override
  void dispose() {
    _dayTimer.cancel();
    super.dispose();
  }
}
