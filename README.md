# markday

A Flutter month calendar that puts a coloured dot under each day that has events, such as tests, online assessments and interviews. A day with more than three events shows a "+N" after its dots.

[Try the example in your browser](https://imgiitroorkee.github.io/mergefest-markday/)

## Where it's going

markday is being built to show upcoming tests, online assessments and interviews in IIT Roorkee's placement app, made by IMG. The better it gets during MergeFest, the sooner students going through placements will be using what you built.

## Usage

```yaml
dependencies:
  markday:
    git: https://github.com/IMGIITRoorkee/mergefest-markday
```

```dart
import 'package:markday/markday.dart';

MarkdayCalendar(
  events: [
    MarkdayEvent(
      title: 'Online assessment',
      date: DateTime(2026, 12, 18, 18),
      color: Colors.indigo,
    ),
  ],
  onDaySelected: (day, events) {
    // show the day's events
  },
)
```

To start with a day selected, pass `initialSelectedDay`. The calendar opens on that day's month unless you also set `initialMonth`, and `onDaySelected` is not called for it:

```dart
MarkdayCalendar(
  events: events,
  initialSelectedDay: DateTime.now(),
)
```

If you pass a `controller`, give it the day instead: `MarkdayController(initialSelectedDay: DateTime.now())`.

To list the selected day's events, pass what `onDaySelected` gives you to `MarkdayDayEvents`:

```dart
MarkdayDayEvents(
  day: selectedDay,
  events: selectedEvents,
  // Optional: draw your own rows and empty state.
  eventBuilder: (context, event) => Text(event.title),
  emptyState: const Text('No tests today.'),
)
```

Export events as an RFC 5545 `.ics` string:

```dart
final ics = eventsToIcs(events);
```

Or build an "Add to Google Calendar" / "Add to Outlook" link for a single event (defaults to 1 hour via `defaultEventDuration`):

```dart
final googleUri = googleCalendarLink(event);
final outlookUri = outlookCalendarLink(event);
```

For a scrolling list of upcoming events grouped by day, use `MarkdayAgenda`:

```dart
MarkdayAgenda(
  events: events,
)
```

To repeat an event, give it a `recurrence`:

```dart
MarkdayEvent(
  title: 'Class test',
  date: DateTime(2027, 1, 5, 9), // the first one
  recurrence: MarkdayRecurrence(
    frequency: MarkdayFrequency.weekly,
    weekdays: {DateTime.tuesday, DateTime.thursday},
    until: DateTime(2027, 4, 30), // inclusive; or use count
    skipDates: {DateTime(2027, 3, 4)},
  ),
)
```

`onDaySelected` gives you the same event object for every occurrence, so `event.date` is the start of the series and `day` is the date of the occurrence.

`MarkdayRecurrence.fromRRule('FREQ=WEEKLY;BYDAY=TU,TH;COUNT=10', start: date)` reads the same rules from iCalendar's RRULE format.

To read or change the visible month and selected day from code, pass a `MarkdayController`:

```dart
final controller = MarkdayController(initialMonth: DateTime(2026, 12));

MarkdayCalendar(controller: controller, events: events);

// Jump to another month or select a day programmatically:
controller.showMonth(DateTime(2027, 1));
controller.selectDay(DateTime(2027, 1, 15));
```

Requires Flutter 3.24 or newer.

## Contributing

markday is part of MergeFest by IMG, IIT Roorkee. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
