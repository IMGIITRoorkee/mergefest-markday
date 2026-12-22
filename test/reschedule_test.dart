import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/event_loading.dart' show withoutRepeats;
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/day_cell.dart';

final first = DateTime(2026, 12, 21, 9);
final original = DateTime(2026, 12, 28, 9);
final moved = DateTime(2027, 1, 2, 14);
final next = DateTime(2027, 1, 4, 9);
final weekly = MarkdayRecurrence(
  frequency: MarkdayFrequency.weekly,
  count: 3,
  rescheduled: {original: moved},
);

MarkdayEvent interview(MarkdayRecurrence rule) => MarkdayEvent(
      title: 'Interview',
      date: first,
      end: DateTime(2026, 12, 21, 10),
      recurrence: rule,
    );

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('a January-only query finds the move and count stays on schedule', () {
    final event = interview(weekly);
    expect(occurrencesBetween(event, first, DateTime(2026, 12, 31)), [first]);
    expect(occurrencesBetween(event, DateTime(2027), DateTime(2027, 1, 31)),
        [moved, next]);
    final item = occurrenceDetailsBetween(event, moved, moved).single;
    expect(item.event, same(event));
    expect(item.originalStart, original);
    expect(item.start, moved);
    expect(item.end, DateTime(2027, 1, 2, 15));
  });

  test('move again by original start, even before the series, then restore',
      () {
    final earlier = DateTime(2026, 11, 30, 16);
    final changes = {original: earlier};
    final rule = weekly.copyWith(rescheduled: changes);
    changes.clear();
    expect(() => rule.rescheduled.clear(), throwsUnsupportedError);
    final event = interview(rule.copyWith());
    expect(occurrencesBetween(event, earlier, next), [earlier, first, next]);
    final restored = interview(rule.copyWith(rescheduled: {}));
    expect(
        occurrencesBetween(restored, earlier, next), [first, original, next]);
    expect(withoutRepeats([event, restored, event]), [event, restored]);
  });

  test('skip and until apply to the source, including when moving past until',
      () {
    final rule = weekly.copyWith(until: original, rescheduled: {
      original: moved,
      next: moved,
    });
    expect(occurrencesBetween(interview(rule), first, next), [first, moved]);
    final skipped = rule.copyWith(skipDates: {DateTime(2026, 12, 28, 18)});
    expect(occurrencesBetween(interview(skipped), first, next), [first]);
  });

  test('ignore the wrong weekday, wrong time and a source beyond count', () {
    final event = interview(weekly.copyWith(rescheduled: {
      DateTime(2026, 12, 29, 9): moved,
      DateTime(2026, 12, 28, 10): moved,
      DateTime(2027, 1, 11, 9): moved,
    }));
    expect(occurrencesBetween(event, first, next), [first, original, next]);
  });

  test('moves do not chain or collapse coincident starts', () {
    final event = interview(weekly.copyWith(rescheduled: {
      first: original,
      original: next,
    }));
    final items = occurrenceDetailsBetween(event, first, next);
    expect(items.map((o) => o.start), [original, next, next]);
    expect(items.map((o) => o.originalStart), [first, original, next]);
  });

  test('a late move covers the next day unless it ends at midnight', () {
    MarkdayEvent late(int minute) => interview(weekly.copyWith(
          rescheduled: {original: DateTime(2027, 1, 2, 23, minute)},
        ));
    expect(eventCoversDay(late(30), DateTime(2027, 1, 3)), isTrue);
    expect(eventCoversDay(late(0), DateTime(2027, 1, 3)), isFalse);
  });

  testWidgets('markers and both callbacks follow moves and restoration',
      (tester) async {
    final event = interview(weekly.copyWith(rescheduled: {
      first: moved,
      original: moved,
    }));
    List<MarkdayEvent>? legacy;
    List<MarkdayOccurrence>? selected;
    Widget calendar(MarkdayEvent series) => wrap(MarkdayCalendar(
          initialMonth: moved,
          events: [series],
          onDaySelected: (_, events) => legacy = events,
          onOccurrencesSelected: (_, items) => selected = items,
        ));
    Finder cell(DateTime day) => find.byWidgetPredicate((widget) =>
        widget is DayCell &&
        widget.day == DateTime(day.year, day.month, day.day));
    List<MarkdayEvent> markers(DateTime day) =>
        tester.widget<DayCell>(cell(day)).events;

    await tester.pumpWidget(calendar(event));
    expect(markers(original), isEmpty);
    expect(markers(moved), [event, event]);
    await tester.tap(cell(moved));
    await tester.pumpAndSettle();
    expect(legacy, [same(event), same(event)]);
    expect(selected!.map((o) => o.originalStart), [first, original]);
    expect(selected!.map((o) => o.start), [moved, moved]);
    expect(selected!.first.event, same(event));

    final restored = interview(weekly.copyWith(rescheduled: {}));
    await tester.pumpWidget(calendar(restored));
    expect(markers(original), [restored]);
    expect(markers(moved), isEmpty);
    await tester.tap(cell(moved));
    expect(legacy, isEmpty);
    expect(selected, isEmpty);
  });

  testWidgets('agenda sorts and displays the new time, retaining the series',
      (tester) async {
    final event = interview(weekly);
    final lunch = MarkdayEvent(title: 'Lunch', date: DateTime(2027, 1, 2, 12));
    await tester.pumpWidget(wrap(MarkdayAgenda(
      events: [event, lunch],
      startDate: moved,
      endDate: moved,
    )));
    expect(tester.getTopLeft(find.text('Lunch')).dy,
        lessThan(tester.getTopLeft(find.text('Interview')).dy));
    expect(find.text('2:00 PM'), findsOneWidget);
    expect(find.text('9:00 AM'), findsNothing);

    await tester.pumpWidget(wrap(MarkdayAgenda(
      events: [event],
      startDate: moved,
      endDate: moved,
      occurrenceBuilder: (_, item) {
        expect(item.event, same(event));
        return Text('Moved from ${item.originalStart.day}');
      },
    )));
    expect(find.text('Moved from 28'), findsOneWidget);
  });
}
