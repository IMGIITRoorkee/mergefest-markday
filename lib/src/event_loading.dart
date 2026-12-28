import 'markday_event.dart';

/// Fetches the events between [firstDay] and [lastDay], both inclusive.
///
/// [MarkdayCalendar] requests the full month grid even in week format,
/// including any days from the months next to it.
typedef MarkdayEventLoader = Future<List<MarkdayEvent>> Function(
  DateTime firstDay,
  DateTime lastDay,
);

/// What has been loaded for each month, keyed by the first of the month.
class MonthEventLoads {
  final _months = <DateTime, _MonthLoad>{};
  var _requests = 0;

  List<MarkdayEvent> eventsFor(DateTime month) =>
      _months[month]?.events ?? const [];

  bool isLoading(DateTime month) => _months[month]?.loading ?? false;

  Object? errorFor(DateTime month) => _months[month]?.error;

  /// Whether [month] has been loaded or asked for, even if the load failed.
  bool has(DateTime month) => _months.containsKey(month);

  /// Whether [month] has neither events nor a load on the way. A month whose
  /// load failed needs loading again.
  bool needsLoad(DateTime month) {
    final load = _months[month];
    return load == null || load.error != null;
  }

  /// Marks [month] as loading and returns a number for the request, to give
  /// back to [finish] or [fail].
  int start(DateTime month) {
    final request = ++_requests;
    _months[month] = _MonthLoad(request: request);
    return request;
  }

  /// Keeps [events] for [month], or returns false when the answer is too late
  /// to use: a newer request for the month was made, or [clear] was called.
  bool finish(DateTime month, int request, List<MarkdayEvent> events) {
    final load = _months[month];
    if (load == null || load.request != request) return false;
    _months[month] = _MonthLoad(
      request: request,
      events: List.unmodifiable(withoutRepeats(events)),
    );
    return true;
  }

  /// Like [finish], for a load that failed with [error].
  bool fail(DateTime month, int request, Object error) {
    final load = _months[month];
    if (load == null || load.request != request) return false;
    _months[month] = _MonthLoad(request: request, error: error);
    return true;
  }

  /// Forgets every month. Answers to earlier requests are then ignored.
  void clear() => _months.clear();
}

class _MonthLoad {
  const _MonthLoad({required this.request, this.events, this.error});

  final int request;
  final List<MarkdayEvent>? events;
  final Object? error;

  bool get loading => events == null && error == null;
}

/// [events] with each event only once, keeping the first of any repeats.
///
/// Two events are the same when every field matches, including the rule they
/// repeat by. A server can send one event in the answers for two months, as
/// the grid of each shows days of the other.
List<MarkdayEvent> withoutRepeats(List<MarkdayEvent> events) {
  final seen = <Object?>{};
  return [
    for (final event in events)
      if (seen.add(_keyOf(event))) event,
  ];
}

Object? _keyOf(MarkdayEvent event) {
  final rule = event.recurrence;
  String sorted(Iterable<Object> values) =>
      (values.map((value) => '$value').toList()..sort()).join(',');
  return (
    event.title,
    event.date,
    event.description,
    event.url,
    event.color,
    event.isDeadline,
    rule == null
        ? null
        : (
            rule.frequency,
            rule.interval,
            sorted(rule.weekdays),
            sorted(rule.monthDays),
            rule.until,
            rule.count,
            sorted(rule.skipDates),
            sorted(rule.rescheduled.entries),
          ),
  );
}
