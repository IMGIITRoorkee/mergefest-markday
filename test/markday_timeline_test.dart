import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';
import 'package:markday/src/material.dart';

void main() {
  final today = DateTime(2026, 12, 18);

  testWidgets('orders group rows by next upcoming event and puts null last', (
    tester,
  ) async {
    final events = [
      MarkdayEvent(title: 'General info', date: DateTime(2026, 12, 18, 9)),
      MarkdayEvent(
        title: 'Globex Interview',
        date: DateTime(2026, 12, 22, 14),
        group: 'Globex',
      ),
      MarkdayEvent(
        title: 'Acme OA',
        date: DateTime(2026, 12, 19, 10),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Old Corp Test',
        date: DateTime(2026, 12, 10, 10),
        group: 'Old Corp',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(today: today, events: events),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final acmeY = tester.getTopLeft(find.text('Acme Corp')).dy;
    final globexY = tester.getTopLeft(find.text('Globex')).dy;
    final oldY = tester.getTopLeft(find.text('Old Corp')).dy;
    final otherY = tester.getTopLeft(find.text('Other')).dy;

    expect(acmeY, lessThan(globexY));
    expect(globexY, lessThan(oldY));
    expect(oldY, lessThan(otherY));
  });

  testWidgets('expands recurring occurrences and reports tapped occurrence day',
      (
    tester,
  ) async {
    MarkdayEvent? tappedEvent;
    DateTime? tappedDay;

    final recurring = MarkdayEvent(
      title: 'Weekly sync',
      date: DateTime(2026, 12, 18, 11),
      group: 'Engineering',
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 3,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(
            today: today,
            firstDay: DateTime(2026, 12, 17),
            lastDay: DateTime(2027, 1, 5),
            events: [recurring],
            onEventTap: (event, day) {
              tappedEvent = event;
              tappedDay = day;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pills = find.text('Weekly sync');
    expect(pills, findsNWidgets(3));

    await tester.tap(pills.at(1));
    await tester.pump();

    expect(tappedEvent, same(recurring));
    expect(tappedDay, DateTime(2026, 12, 25, 11));
  });

  testWidgets('renders event titles on 360px phone width, dark theme, and RTL',
      (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Acme Corp assessment',
        date: DateTime(2026, 12, 18, 10),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Globex interview',
        date: DateTime(2026, 12, 20, 14),
        group: 'Globex',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MarkdayTimeline(today: today, events: events),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Acme Corp'), findsOneWidget);
    expect(find.text('Globex'), findsOneWidget);
    expect(find.text('Acme Corp assessment'), findsOneWidget);
    expect(find.text('Globex interview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'mirrors event pills in RTL at 1200px wide initially and after drag', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Earlier OA',
        date: DateTime(2026, 12, 18, 10),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Later Interview',
        date: DateTime(2026, 12, 21, 14),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Follow-up Round',
        date: DateTime(2026, 12, 28, 10),
        group: 'Acme Corp',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MarkdayTimeline(today: today, events: events),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final earlierRect = tester.getRect(find.text('Earlier OA'));
    final laterRect = tester.getRect(find.text('Later Interview'));

    // Both pills sit inside the visible grid to the left of the pinned group column.
    expect(earlierRect.left, greaterThanOrEqualTo(0));
    expect(earlierRect.right, lessThanOrEqualTo(1200 - 112));
    // Earlier dates sit to the right of later dates in RTL.
    expect(earlierRect.center.dx, greaterThan(laterRect.center.dx));

    // Dragging horizontally on the RTL grid keeps pills visible and shifts them.
    await tester.dragFrom(const Offset(500, 68), const Offset(250, 0));
    await tester.pumpAndSettle();

    final afterEarlier = tester.getRect(find.text('Earlier OA'));
    expect(afterEarlier.center.dx, greaterThan(earlierRect.center.dx));
    expect(find.text('Follow-up Round'), findsOneWidget);
  });

  testWidgets('two-finger pinch zooms event bars instead of scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Sprint Review',
        date: DateTime(2026, 12, 18, 10),
        end: DateTime(2026, 12, 20, 18),
        group: 'Engineering',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(today: today, events: events),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pillFinder = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Sprint Review');
    final widthBefore = tester.getSize(pillFinder).width;
    final center = tester.getCenter(pillFinder);

    final p1 =
        await tester.startGesture(center - const Offset(20, 0), pointer: 1);
    final p2 =
        await tester.startGesture(center + const Offset(20, 0), pointer: 2);
    await tester.pump();
    await p1.moveBy(const Offset(-25, 0));
    await p2.moveBy(const Offset(25, 0));
    await tester.pump();
    await p1.up();
    await p2.up();
    await tester.pumpAndSettle();

    final widthAfter = tester.getSize(pillFinder).width;
    expect(widthAfter, greaterThan(widthBefore));
  });

  testWidgets('renders 100 groups and 1,000 events smoothly', (tester) async {
    final events = <MarkdayEvent>[
      for (var i = 0; i < 1000; i++)
        MarkdayEvent(
          title: 'Event $i',
          date: DateTime(2026, 12, 18 + (i % 180), 9 + (i % 8)),
          group: 'Company ${i % 100}',
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(today: today, events: events),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Company 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'keeps pills visible in RTL with 54 events before and after 900px drag', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = <MarkdayEvent>[
      for (var i = 0; i < 54; i++)
        MarkdayEvent(
          title: 'Drive $i',
          date: DateTime(2026, 12, 18 + (i % 45), 9 + (i % 6)),
          group: 'Company ${i % 8}',
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MarkdayTimeline(today: today, events: events),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final initialVisible = find.byWidgetPredicate((w) {
      if (w is! Semantics || w.properties.label == null) return false;
      final box = tester.renderObject(find.byWidget(w)) as RenderBox;
      if (!box.hasSize) return false;
      final topLeft = box.localToGlobal(Offset.zero);
      return topLeft.dx >= 0 && topLeft.dx + box.size.width <= 1200 - 112;
    });
    expect(initialVisible, findsWidgets);

    await tester.drag(find.byType(MarkdayTimeline), const Offset(900, 0));
    await tester.pumpAndSettle();

    final afterDragVisible = find.byWidgetPredicate((w) {
      if (w is! Semantics || w.properties.label == null) return false;
      final box = tester.renderObject(find.byWidget(w)) as RenderBox;
      if (!box.hasSize) return false;
      final topLeft = box.localToGlobal(Offset.zero);
      return topLeft.dx + box.size.width > 0 && topLeft.dx < 1200 - 112;
    });
    expect(afterDragVisible, findsWidgets);
  });

  testWidgets(
      'zoomed-out narrow pills use Tooltip fallback and keep row height steady',
      (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Narrow Milestone',
        date: DateTime(2026, 12, 18, 10),
        group: 'Engineering',
      ),
      MarkdayEvent(
        title: 'Same Day Sync',
        date: DateTime(2026, 12, 18, 15),
        group: 'Engineering',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(
            today: today,
            initialVisibleDays: 180,
            events: events,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // At 180 visible days (~3.8px/day), 1-day pills are < 22px wide so text is
    // omitted in favor of Tooltip + Semantics rather than clipped 1-letter fragments.
    expect(find.text('Narrow Milestone'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Narrow Milestone',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Narrow Milestone',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'merges touching pills at 360px fully zoomed out so no pills overlap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = [
      MarkdayEvent(
        title: 'Acme resume deadline',
        date: DateTime(2026, 12, 20, 10),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Acme OA',
        date: DateTime(2026, 12, 22, 14),
        group: 'Acme Corp',
      ),
      MarkdayEvent(
        title: 'Daily standup',
        date: DateTime(2026, 12, 18, 9),
        group: 'Daily Series',
        recurrence: MarkdayRecurrence(
          frequency: MarkdayFrequency.daily,
          count: 120,
        ),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdayTimeline(
            today: today,
            initialVisibleDays: 180,
            events: events,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pillRects = <Rect>[];
    for (final element in find
        .byWidgetPredicate(
          (w) => w is Semantics && w.properties.button == true,
        )
        .evaluate()) {
      final box = element.renderObject as RenderBox;
      if (!box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      pillRects.add(topLeft & box.size);
    }

    expect(pillRects.length, greaterThanOrEqualTo(2));
    for (var i = 0; i < pillRects.length; i++) {
      for (var j = i + 1; j < pillRects.length; j++) {
        expect(
          pillRects[i].overlaps(pillRects[j]),
          isFalse,
          reason:
              'Pill $i (${pillRects[i]}) overlaps pill $j (${pillRects[j]})',
        );
      }
    }

    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Tooltip &&
            w.message == '2 events: Acme resume deadline, Acme OA',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == '120 events: Daily standup',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'tapping a merged pill zooms in until its pills separate instead of firing onEventTap',
    (tester) async {
      final tapped = <String>[];
      final d1 = DateTime(2026, 3, 10);
      final d2 = DateTime(2026, 3, 11);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 240,
              child: MarkdayTimeline(
                today: d1,
                firstDay: DateTime(2026, 1, 1),
                lastDay: DateTime(2026, 12, 31),
                initialVisibleDays: 180,
                maxVisibleDays: 240,
                onEventTap: (event, _) => tapped.add(event.title),
                events: [
                  MarkdayEvent(title: 'First Kickoff', date: d1, group: 'Team'),
                  MarkdayEvent(title: 'Second Review', date: d2, group: 'Team'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zoomed out to 180 days: the two adjacent pills merge into one pill.
      final mergedFinder = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith('2 events:') ?? false),
      );
      expect(mergedFinder, findsOneWidget);

      // Tapping the merged pill zooms in and separates them without firing onEventTap.
      await tester.tap(mergedFinder);
      await tester.pumpAndSettle();

      expect(tapped, isEmpty);
      expect(mergedFinder, findsNothing);
      expect(find.text('First Kickoff'), findsOneWidget);
      expect(find.text('Second Review'), findsOneWidget);

      // Tapping each separated pill now fires onEventTap for that specific event.
      await tester.tap(find.text('Second Review'));
      await tester.pumpAndSettle();
      expect(tapped, ['Second Review']);
    },
  );

  testWidgets(
    'merged pill falls back to onEventTap when already at max zoom and separates cleanly in RTL',
    (tester) async {
      final tapped = <String>[];
      final d1 = DateTime(2026, 3, 10);
      final d2 = DateTime(2026, 3, 11);

      // Edge case: already at max zoom (initialVisibleDays: 2) -> falls back to onEventTap
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 240,
              child: MarkdayTimeline(
                today: d1,
                firstDay: DateTime(2026, 1, 1),
                lastDay: DateTime(2026, 12, 31),
                initialVisibleDays: 2,
                minVisibleDays: 2,
                onEventTap: (event, _) => tapped.add(event.title),
                events: [
                  MarkdayEvent(title: 'Locked A', date: d1, group: 'Team'),
                  MarkdayEvent(title: 'Locked B', date: d2, group: 'Team'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // At max zoom (initialVisibleDays: 2 -> dayWidth == maxW), d1 and d2 are already separate.
      await tester.tap(find.text('Locked A'));
      await tester.pumpAndSettle();
      expect(tapped, ['Locked A']);

      final mergedFinder = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith('2 events:') ?? false),
      );

      // Edge case: RTL directionality separates merged pills on tap
      tapped.clear();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 240,
                child: MarkdayTimeline(
                  today: d1,
                  firstDay: DateTime(2026, 1, 1),
                  lastDay: DateTime(2026, 12, 31),
                  initialVisibleDays: 180,
                  maxVisibleDays: 240,
                  onEventTap: (event, _) => tapped.add(event.title),
                  events: [
                    MarkdayEvent(title: 'RTL First', date: d1, group: 'Team'),
                    MarkdayEvent(title: 'RTL Second', date: d2, group: 'Team'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(mergedFinder);
      await tester.pumpAndSettle();
      expect(tapped, isEmpty);
      expect(find.text('RTL First'), findsOneWidget);
      expect(find.text('RTL Second'), findsOneWidget);
    },
  );
}
