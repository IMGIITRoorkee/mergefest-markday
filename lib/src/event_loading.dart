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
  final _latestById = <String, ({int request, MarkdayEvent event})>{};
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
  ///
  /// For events with a non-empty [MarkdayEvent.id], the version from the
  /// highest request number wins across all loaded months. An out-of-order
  /// response from an earlier request keeps the newer version instead of
  /// overwriting it.
  bool finish(DateTime month, int request, List<MarkdayEvent> events) {
    final load = _months[month];
    if (load == null || load.request != request) return false;
    final deduped = withoutRepeats(events);
    final updatedIds = <String>{};
    final resolved = <MarkdayEvent>[];

    for (final event in deduped) {
      final id = event.id;
      if (id == null || id.isEmpty) {
        resolved.add(event);
        continue;
      }
      final existing = _latestById[id];
      if (existing == null || request >= existing.request) {
        _latestById[id] = (request: request, event: event);
        if (existing != null) updatedIds.add(id);
        resolved.add(event);
      } else {
        resolved.add(existing.event);
      }
    }

    _months[month] = _MonthLoad(
      request: request,
      events: List.unmodifiable(resolved),
    );

    if (updatedIds.isNotEmpty) {
      for (final entry in _months.entries) {
        if (entry.key == month) continue;
        final cached = entry.value;
        final cachedEvents = cached.events;
        if (cachedEvents == null) continue;
        var changed = false;
        final refreshed = [
          for (final event in cachedEvents)
            if (event.id != null && updatedIds.contains(event.id))
              () {
                final latest = _latestById[event.id!]!.event;
                if (!identical(latest, event)) changed = true;
                return latest;
              }()
            else
              event,
        ];
        if (changed) {
          _months[entry.key] = _MonthLoad(
            request: cached.request,
            events: List.unmodifiable(refreshed),
          );
        }
      }
    }
    return true;
  }

  /// Like [finish], for a load that failed with [error].
  bool fail(DateTime month, int request, Object error) {
    final load = _months[month];
    if (load == null || load.request != request) return false;
    _months[month] = _MonthLoad(request: request, error: error);
    return true;
  }

  /// Forgets every month and cached per-id latest versions. Answers to earlier
  /// requests are then ignored.
  void clear() {
    _months.clear();
    _latestById.clear();
  }
}

class _MonthLoad {
  const _MonthLoad({required this.request, this.events, this.error});

  final int request;
  final List<MarkdayEvent>? events;
  final Object? error;

  bool get loading => events == null && error == null;
}

/// [events] with each event only once.
///
/// Events with a non-empty [MarkdayEvent.id] collapse to one entry where the
/// later entry in [events] wins (keeping the first occurrence's position).
/// Events without an `id` (`null` or `""`) are the same when every field
/// matches, including [MarkdayEvent.end] and the rule they repeat by, keeping
/// the first occurrence. A server can send one event in the answers for two
/// months, as the grid of each shows days of the other.
List<MarkdayEvent> withoutRepeats(List<MarkdayEvent> events) {
  final result = <MarkdayEvent>[];
  final indexById = <String, int>{};
  final seen = <Object?>{};
  for (final event in events) {
    final id = event.id;
    if (id != null && id.isNotEmpty) {
      final existingIndex = indexById[id];
      if (existingIndex != null) {
        result[existingIndex] = event;
      } else {
        indexById[id] = result.length;
        result.add(event);
      }
    } else if (seen.add(_keyOf(event))) {
      result.add(event);
    }
  }
  return result;
}

Object? _keyOf(MarkdayEvent event) {
  final rule = event.recurrence;
  String sorted(Iterable<Object> values) =>
      (values.map((value) => '$value').toList()..sort()).join(',');
  return (
    event.title,
    event.date,
    event.end,
    event.description,
    event.url,
    event.color,
    event.isDeadline,
    event.isAllDay,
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
