import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/event_loading.dart';
import 'package:markday/src/material.dart';
import 'package:markday/src/widgets/event_markers.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

/// A server that answers only when a test tells it to, in any order.
class FakeServer {
  final requests = <Request>[];

  Future<List<MarkdayEvent>> load(DateTime firstDay, DateTime lastDay) {
    final request = Request(firstDay, lastDay);
    requests.add(request);
    return request.answer.future;
  }

  /// The latest request for the grid that starts on [firstDay].
  Request forGrid(DateTime firstDay) =>
      requests.lastWhere((request) => request.firstDay == firstDay);
}

class Request {
  Request(this.firstDay, this.lastDay);

  final DateTime firstDay;
  final DateTime lastDay;
  final answer = Completer<List<MarkdayEvent>>();
}

// The grids of December 2026, January 2027 and February 2027 start on these
// days, as full Monday-to-Sunday weeks.
final decemberGrid = DateTime(2026, 11, 30);
final januaryGrid = DateTime(2026, 12, 28);
final februaryGrid = DateTime(2027, 2, 1);

MarkdayEvent event(String title, DateTime date) =>
    MarkdayEvent(title: title, date: date);

/// Lets the slide to another month finish. The loading bar never settles, so
/// pumpAndSettle can't be used while a month loads.
Future<void> finishSlide(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

final dots = find.byType(MarkerDot);
final loadingBar = find.byType(LinearProgressIndicator);
final errorMessage = find.text("Couldn't load this month's events");

void main() {
  testWidgets('week navigation loads and reuses the focused month across years',
      (tester) async {
    final server = FakeServer();
    final controller =
        MarkdayController(initialSelectedDay: DateTime(2026, 12, 30));
    addTearDown(controller.dispose);
    Widget calendar(MarkdayFormat format) => wrap(MarkdayCalendar(
          controller: controller,
          format: format,
          eventLoader: server.load,
        ));

    await tester.pumpWidget(calendar(MarkdayFormat.week));
    final december = server.forGrid(decemberGrid);
    expect(december.lastDay, DateTime(2027, 1, 3));
    final interview = event('Interview', DateTime(2027, 1, 2));
    december.answer.complete([interview]);
    await tester.pumpAndSettle();
    expect(server.requests, [december]);
    expect(dots, findsOneWidget);

    controller.nextWeek();
    await tester.pump();
    expect(loadingBar, findsOneWidget);
    final exam = event('Exam', DateTime(2027, 1, 6));
    server.forGrid(januaryGrid).answer.complete([interview, exam]);
    await tester.pumpAndSettle();
    expect(dots, findsOneWidget);
    expect(controller.loadedEvents, contains(exam));

    controller.previousWeek();
    await tester.pumpAndSettle();
    expect(controller.loadedEvents, [interview]);
    expect(dots, findsOneWidget);
    await tester.pumpWidget(calendar(MarkdayFormat.month));
    await tester.pumpAndSettle();
    expect(server.requests, hasLength(2));
  });

  testWidgets('asks for the days the grid shows when weeks start on Sunday',
      (tester) async {
    final server = FakeServer();
    Widget calendar(int firstDayOfWeek) => wrap(MarkdayCalendar(
          initialMonth: DateTime(2026, 12),
          eventLoader: server.load,
          firstDayOfWeek: firstDayOfWeek,
        ));

    await tester.pumpWidget(calendar(DateTime.sunday));
    expect(server.requests, hasLength(1));
    expect(server.requests.single.firstDay, DateTime(2026, 11, 29));
    expect(server.requests.single.lastDay, DateTime(2027, 1, 2));
    server.requests.single.answer.complete([]);
    await tester.pump();

    // Back to Monday: the grid covers other days, so it loads again.
    await tester.pumpWidget(calendar(DateTime.monday));
    expect(server.requests, hasLength(2));
    expect(server.requests.last.firstDay, decemberGrid);
    expect(server.requests.last.lastDay, DateTime(2027, 1, 3));
  });

  testWidgets('loads the grid on screen and shows a bar until it arrives',
      (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2026, 12),
      eventLoader: server.load,
    )));

    expect(server.requests, hasLength(1));
    expect(server.requests.single.firstDay, decemberGrid);
    expect(server.requests.single.lastDay, DateTime(2027, 1, 3));
    expect(loadingBar, findsOneWidget);
    expect(dots, findsNothing);

    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10, 9))]);
    await tester.pump();

    expect(loadingBar, findsNothing);
    expect(dots, findsOneWidget);
  });

  testWidgets('can be used while a month loads', (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    await tester.tap(find.text('15'));
    await tester.pump();
    expect(controller.selectedDay, DateTime(2026, 12, 15));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);
    expect(server.requests.map((request) => request.firstDay),
        [decemberGrid, januaryGrid]);
  });

  testWidgets('a late answer only fills the month it was asked for',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    // Quickly from December to February, while December is still loading.
    controller.nextMonth();
    controller.nextMonth();
    await finishSlide(tester);

    server
        .forGrid(februaryGrid)
        .answer
        .complete([event('Feb test', DateTime(2027, 2, 10))]);
    await tester.pump();
    server.forGrid(decemberGrid).answer.complete([
      event('Dec A', DateTime(2026, 12, 10)),
      event('Dec B', DateTime(2026, 12, 11)),
    ]);
    await tester.pump();

    expect(find.text('February 2027'), findsOneWidget);
    expect(controller.loadedEvents.map((e) => e.title), ['Feb test']);
    expect(dots, findsOneWidget);

    // December kept its own answer, and January is still waiting for its.
    controller.showMonth(DateTime(2026, 12));
    await finishSlide(tester);
    expect(controller.loadedEvents.map((e) => e.title), ['Dec A', 'Dec B']);
    expect(dots, findsNWidgets(2));
    controller.nextMonth();
    await finishSlide(tester);
    expect(controller.isLoadingEvents, isTrue);
    expect(server.requests, hasLength(3));
  });

  testWidgets('an event sent twice shows once', (tester) async {
    final server = FakeServer();
    final interview = event('Interview', DateTime(2026, 12, 10, 9));
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      // Also in the app's own list.
      events: [event('Interview', DateTime(2026, 12, 10, 9))],
      eventLoader: server.load,
    )));

    server.requests.single.answer.complete([
      interview,
      event('Interview', DateTime(2026, 12, 10, 9)),
      // Same title and day, different time: a different event.
      event('Interview', DateTime(2026, 12, 10, 15)),
    ]);
    await tester.pump();

    expect(controller.loadedEvents, hasLength(2));
    expect(dots, findsNWidgets(2));
  });

  testWidgets('the same event in two months shows once in each',
      (tester) async {
    final server = FakeServer();
    // 2 January is in the grids of both December and January.
    final newYear = event('Hackathon', DateTime(2027, 1, 2));
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    server.forGrid(decemberGrid).answer.complete([newYear]);
    await tester.pump();
    expect(dots, findsOneWidget);

    controller.nextMonth();
    await finishSlide(tester);
    server.forGrid(januaryGrid).answer.complete([newYear]);
    await tester.pump();
    expect(dots, findsOneWidget);
  });

  testWidgets('events with different URLs are kept as distinct events',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    final date = DateTime(2026, 12, 10, 9);

    MarkdayEvent linked(Uri url) => MarkdayEvent(
          title: 'Online assessment',
          date: date,
          url: url,
        );

    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    server.requests.single.answer.complete([
      linked(Uri.parse('https://example.com/one')),
      linked(Uri.parse('https://example.com/one')),
      linked(Uri.parse('https://example.com/two')),
    ]);
    await tester.pump();

    expect(controller.loadedEvents, hasLength(2));
    expect(
      controller.loadedEvents.map((event) => event.url!.toString()),
      [
        'https://example.com/one',
        'https://example.com/two',
      ],
    );
  });

  testWidgets(
      'an event and a deadline with the same title and date stay distinct',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    final date = DateTime(2026, 12, 10, 9);

    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    server.requests.single.answer.complete([
      MarkdayEvent(title: 'Placement drive', date: date),
      MarkdayEvent(title: 'Placement drive', date: date, isDeadline: true),
      MarkdayEvent(title: 'Placement drive', date: date, isDeadline: true),
    ]);
    await tester.pump();

    expect(controller.loadedEvents, hasLength(2));
    expect(
      controller.loadedEvents.map((event) => event.isDeadline),
      [false, true],
    );
    expect(dots, findsNWidgets(2));
  });

  testWidgets('repeating events are the same only if their rules match',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    MarkdayEvent weekly(Set<int> weekdays) => MarkdayEvent(
          title: 'Class',
          date: DateTime(2026, 12, 1),
          recurrence: MarkdayRecurrence(
            frequency: MarkdayFrequency.weekly,
            weekdays: weekdays,
          ),
        );
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    server.requests.single.answer.complete([
      weekly({DateTime.tuesday, DateTime.thursday}),
      weekly({DateTime.thursday, DateTime.tuesday}),
      weekly({DateTime.friday}),
    ]);
    await tester.pump();

    expect(controller.loadedEvents, hasLength(2));
  });

  testWidgets('a failed load shows a message, and retry loads it again',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      events: [event('Holiday', DateTime(2026, 12, 25))],
      eventLoader: server.load,
    )));

    server.requests.single.answer.completeError(Exception('offline'));
    await tester.pump();

    expect(errorMessage, findsOneWidget);
    expect(loadingBar, findsNothing);
    expect(controller.eventsError, isA<Exception>());
    // The app's own events still show.
    expect(dots, findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(errorMessage, findsNothing);
    expect(loadingBar, findsOneWidget);
    expect(server.requests, hasLength(2));

    server.requests.last.answer.complete([event('OA', DateTime(2026, 12, 10))]);
    await tester.pump();
    expect(controller.eventsError, isNull);
    expect(dots, findsNWidgets(2));
  });

  testWidgets('a loader that throws straight away counts as a failed load',
      (tester) async {
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2026, 12),
      eventLoader: (firstDay, lastDay) => throw StateError('no network'),
    )));
    await tester.pump();

    expect(errorMessage, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed month is tried again when the user comes back to it',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    server.requests.single.answer.completeError(Exception('offline'));
    await tester.pump();

    controller.nextMonth();
    controller.previousMonth();
    await finishSlide(tester);

    expect(server.requests.map((request) => request.firstDay),
        [decemberGrid, januaryGrid, decemberGrid]);
    expect(errorMessage, findsNothing);
    expect(loadingBar, findsOneWidget);
  });

  testWidgets('rebuilding does not load again, even after a failure',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    // A new closure on every build, as most apps write it.
    Widget build() => wrap(MarkdayCalendar(
          controller: controller,
          eventLoader: (firstDay, lastDay) => server.load(firstDay, lastDay),
        ));
    await tester.pumpWidget(build());
    server.requests.single.answer.completeError(Exception('offline'));
    await tester.pump();

    await tester.pumpWidget(build());
    await tester.pumpWidget(build());

    expect(server.requests, hasLength(1));
    expect(errorMessage, findsOneWidget);
  });

  testWidgets('retry loads the failed month again and keeps the others',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10))]);
    controller.nextMonth();
    await finishSlide(tester);
    server.forGrid(januaryGrid).answer.completeError(Exception('offline'));
    await tester.pump();

    await tester.tap(find.text('Retry'));
    await tester.pump();
    server.requests.last.answer.complete(const []);
    controller.previousMonth();
    await finishSlide(tester);

    expect(server.requests.map((request) => request.firstDay),
        [decemberGrid, januaryGrid, januaryGrid]);
    expect(dots, findsOneWidget);
  });

  testWidgets('retryEvents does nothing unless the month failed',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    controller.retryEvents();
    server.requests.single.answer.complete(const []);
    await tester.pump();
    controller.retryEvents();

    expect(server.requests, hasLength(1));
  });

  testWidgets('can show its own error widget', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2026, 12),
      eventLoader: server.load,
      loadErrorBuilder: (context, error, retry) =>
          TextButton(onPressed: retry, child: Text('Oops: $error')),
    )));
    server.requests.single.answer.completeError('timeout');
    await tester.pump();

    await tester.tap(find.text('Oops: timeout'));
    await tester.pump();
    expect(server.requests, hasLength(2));
  });

  testWidgets('remembers loaded months until reloadEvents is called',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10))]);
    await tester.pump();

    controller.nextMonth();
    await finishSlide(tester);
    server.forGrid(januaryGrid).answer.complete(const []);
    controller.previousMonth();
    await finishSlide(tester);

    // Straight away, with no new request.
    expect(server.requests, hasLength(2));
    expect(loadingBar, findsNothing);
    expect(dots, findsOneWidget);

    controller.reloadEvents();
    await tester.pump();
    expect(server.requests, hasLength(3));
    expect(controller.isLoadingEvents, isTrue);
    expect(controller.loadedEvents, isEmpty);

    server.requests.last.answer
        .complete([event('Moved OA', DateTime(2026, 12, 11))]);
    await tester.pump();
    expect(controller.loadedEvents.single.title, 'Moved OA');
  });

  testWidgets('an answer to a request from before reloadEvents is dropped',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));

    controller.reloadEvents();
    await tester.pump();
    server.requests.last.answer.complete([event('New', DateTime(2026, 12, 9))]);
    server.requests.first.answer
        .complete([event('Old', DateTime(2026, 12, 8))]);
    await tester.pump();

    expect(controller.loadedEvents.single.title, 'New');
  });

  testWidgets('removing the calendar while it loads is safe', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(wrap(MarkdayCalendar(
      initialMonth: DateTime(2026, 12),
      eventLoader: server.load,
    )));
    await tester.pumpWidget(wrap(const SizedBox()));

    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10))]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing the calendar while it loads is safe, with a controller',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    var notified = 0;
    controller.addListener(() => notified++);
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    await tester.pumpWidget(wrap(const SizedBox()));
    notified = 0;

    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10))]);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(notified, 0);
    expect(controller.loadedEvents, isEmpty);
  });

  testWidgets('the controller tells listeners when events arrive',
      (tester) async {
    final server = FakeServer();
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    final seen = <List<String>>[];
    controller.addListener(() {
      seen.add(controller.loadedEvents.map((e) => e.title).toList());
    });
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      eventLoader: server.load,
    )));
    expect(controller.isLoadingEvents, isTrue);

    server.requests.single.answer
        .complete([event('OA', DateTime(2026, 12, 10))]);
    await tester.pump();

    expect(controller.isLoadingEvents, isFalse);
    expect(seen.last, ['OA']);
  });

  testWidgets('without an eventLoader nothing changes', (tester) async {
    final controller = MarkdayController(initialMonth: DateTime(2026, 12));
    await tester.pumpWidget(wrap(MarkdayCalendar(
      controller: controller,
      events: [event('OA', DateTime(2026, 12, 10))],
    )));

    expect(loadingBar, findsNothing);
    expect(dots, findsOneWidget);
    expect(controller.isLoadingEvents, isFalse);
    expect(controller.loadedEvents, isEmpty);
    controller.reloadEvents();
    await tester.pump();
    expect(loadingBar, findsNothing);
  });

  group('withoutRepeats and event ids', () {
    test('collapses matching ids with the later entry winning in place', () {
      final first = MarkdayEvent(
        id: '42',
        title: 'OA (6 PM)',
        date: DateTime(2026, 12, 10, 18),
      );
      final other = MarkdayEvent(
        id: '99',
        title: 'Resume deadline',
        date: DateTime(2026, 12, 11, 23, 59),
      );
      final updated = MarkdayEvent(
        id: '42',
        title: 'OA (7 PM)',
        date: DateTime(2026, 12, 10, 19),
      );

      final result = withoutRepeats([first, other, updated]);

      expect(result, [updated, other]);
    });

    test('treats empty id like null and keeps events differing only in end',
        () {
      final start = DateTime(2026, 12, 10, 9);
      final shortNull = MarkdayEvent(
        title: 'Interview',
        date: start,
        end: DateTime(2026, 12, 10, 10),
      );
      final shortEmpty = MarkdayEvent(
        id: '',
        title: 'Interview',
        date: start,
        end: DateTime(2026, 12, 10, 10),
      );
      final longEmpty = MarkdayEvent(
        id: '',
        title: 'Interview',
        date: start,
        end: DateTime(2026, 12, 10, 11),
      );
      final noEnd = MarkdayEvent(
        title: 'Interview',
        date: start,
      );

      final result = withoutRepeats([shortNull, shortEmpty, longEmpty, noEnd]);

      expect(result, hasLength(3));
      expect(result[0].end, DateTime(2026, 12, 10, 10));
      expect(result[1].end, DateTime(2026, 12, 10, 11));
      expect(result[2].end, isNull);
    });

    testWidgets('loader copy wins over widget.events with the same id',
        (tester) async {
      final server = FakeServer();
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      addTearDown(controller.dispose);
      List<MarkdayEvent>? tappedEvents;

      final local = MarkdayEvent(
        id: '42',
        title: 'OA (6 PM local)',
        date: DateTime(2026, 12, 10, 18),
      );
      final remote = MarkdayEvent(
        id: '42',
        title: 'OA (7 PM server)',
        date: DateTime(2026, 12, 10, 19),
      );

      await tester.pumpWidget(wrap(MarkdayCalendar(
        controller: controller,
        events: [local],
        eventLoader: server.load,
        onDaySelected: (_, events) => tappedEvents = events,
      )));

      server.requests.single.answer.complete([remote]);
      await tester.pump();

      expect(dots, findsOneWidget);
      await tester.tap(find.text('10'));
      await tester.pump();
      expect(tappedEvents, [remote]);
    });

    testWidgets('a newer month load updates an earlier cached month by id',
        (tester) async {
      final server = FakeServer();
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      addTearDown(controller.dispose);

      final oldVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (6 PM)',
        date: DateTime(2027, 1, 2, 18),
      );
      final newVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (7 PM)',
        date: DateTime(2027, 1, 2, 19),
      );

      await tester.pumpWidget(wrap(MarkdayCalendar(
        controller: controller,
        eventLoader: server.load,
      )));

      server.forGrid(decemberGrid).answer.complete([oldVersion]);
      await tester.pump();
      expect(controller.loadedEvents, [oldVersion]);

      controller.nextMonth();
      await finishSlide(tester);
      server.forGrid(januaryGrid).answer.complete([newVersion]);
      await tester.pump();
      expect(controller.loadedEvents, [newVersion]);

      controller.previousMonth();
      await finishSlide(tester);
      expect(controller.loadedEvents, [newVersion]);
      expect(dots, findsOneWidget);
    });

    testWidgets('an out-of-order late response cannot overwrite a newer id',
        (tester) async {
      final server = FakeServer();
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      addTearDown(controller.dispose);

      final older = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (6 PM)',
        date: DateTime(2027, 1, 2, 18),
      );
      final newer = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (7 PM)',
        date: DateTime(2027, 1, 2, 19),
      );

      await tester.pumpWidget(wrap(MarkdayCalendar(
        controller: controller,
        eventLoader: server.load,
      )));

      // Move to January while December's request is still in flight.
      controller.nextMonth();
      await finishSlide(tester);

      // January (request 2) answers first; December (request 1) answers late.
      server.forGrid(januaryGrid).answer.complete([newer]);
      await tester.pump();
      server.forGrid(decemberGrid).answer.complete([older]);
      await tester.pump();

      expect(controller.loadedEvents, [newer]);
      controller.previousMonth();
      await finishSlide(tester);
      expect(controller.loadedEvents, [newer]);
    });

    test(
        'MonthEventLoads.clear drops cached months so a fresh load replaces them',
        () {
      final loads = MonthEventLoads();
      final dec = DateTime(2026, 12);
      final jan = DateTime(2027, 1);

      final oldVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (6 PM)',
        date: DateTime(2027, 1, 2, 18),
      );
      final newVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (7 PM)',
        date: DateTime(2027, 1, 2, 19),
      );

      final decReq = loads.start(dec);
      final janReq = loads.start(jan);
      expect(loads.finish(jan, janReq, [newVersion]), isTrue);
      expect(loads.finish(dec, decReq, [oldVersion]), isTrue);
      expect(loads.eventsFor(dec), [newVersion]);

      // Clearing drops cached months so a later load starts fresh.
      loads.clear();
      expect(loads.eventsFor(dec), isEmpty);
      expect(loads.eventsFor(jan), isEmpty);

      // A new load after clear keeps its own version of the id.
      final freshReq = loads.start(dec);
      expect(loads.finish(dec, freshReq, [oldVersion]), isTrue);
      expect(loads.eventsFor(dec), [oldVersion]);
    });

    testWidgets('reloadEvents clears per-id state and drops pre-reload answers',
        (tester) async {
      final server = FakeServer();
      final controller = MarkdayController(initialMonth: DateTime(2026, 12));
      addTearDown(controller.dispose);

      final firstVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (6 PM)',
        date: DateTime(2026, 12, 10, 18),
      );
      final staleInFlight = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (stale)',
        date: DateTime(2026, 12, 10, 17),
      );
      final reloadedVersion = MarkdayEvent(
        id: 'oa-42',
        title: 'OA (8 PM)',
        date: DateTime(2026, 12, 10, 20),
      );

      await tester.pumpWidget(wrap(MarkdayCalendar(
        controller: controller,
        eventLoader: server.load,
      )));
      server.forGrid(decemberGrid).answer.complete([firstVersion]);
      await tester.pump();
      expect(controller.loadedEvents, [firstVersion]);

      // Start a second month load that stays in flight across reloadEvents.
      controller.nextMonth();
      await finishSlide(tester);
      final preReloadJan = server.forGrid(januaryGrid);

      controller.reloadEvents();
      await tester.pump();
      expect(controller.loadedEvents, isEmpty);

      // Post-reload answer wins, and pre-reload in-flight answer is dropped.
      server.requests.last.answer.complete([reloadedVersion]);
      preReloadJan.answer.complete([staleInFlight]);
      await tester.pump();

      expect(controller.loadedEvents, [reloadedVersion]);
      controller.previousMonth();
      await finishSlide(tester);
      server.requests.last.answer.complete([firstVersion]);
      await tester.pump();
      expect(controller.loadedEvents, [firstVersion]);
    });
  });
}
