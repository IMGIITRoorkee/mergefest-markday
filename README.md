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

Pass an optional `end` to `MarkdayEvent` for multi-day events such as a hiring drive or bootcamp:

```dart
MarkdayEvent(
  title: 'Hiring drive',
  date: DateTime(2026, 12, 10, 9),
  end: DateTime(2026, 12, 12, 18),
  color: Colors.teal,
)
```

Multi-day events render as horizontal bars across the days they cover (wrapping onto the next week row when needed), while single-day events keep their dots. An `end` at exact midnight (`00:00:00.000`) ends at the close of the previous day and does not mark the midnight date. If `end` is before `date`, it is clamped to `date` and treated as a single-day event. `onDaySelected` includes the event on every day it covers.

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

One-off events export in UTC. Recurring events keep their original clock time.
For example, a local Tuesday at 02:00 imports as Tuesday at 02:00 in the
receiver's time zone (a floating time). No named time zone travels with the
file. Explicit UTC series stay in UTC, so their local display can change with
daylight saving. Calendar apps may handle floating times and DST gaps differently.

Each series uses one `VEVENT`. Skipped dates become `EXDATE` and still count
towards `COUNT`. If the first date falls outside the pattern, it becomes an
`RDATE` and the rule starts on the first matching date with one fewer occurrence
when counted. If none can occur, only the original start and exclusions remain.
`MarkdayRecurrence.fromRRule` reads the rule itself. Apply `RDATE` and `EXDATE`
separately to recover the full set of dates.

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

If your events come from a server, give an `eventLoader` instead of loading them all first. It's called with the first and last day of the grid each time the user moves to a month it hasn't loaded:

```dart
MarkdayCalendar(
  controller: controller,
  eventLoader: (firstDay, lastDay) => api.getEvents(firstDay, lastDay),
)
```

- A thin bar shows under the header while a month loads, and the calendar can still be used.
- An answer always fills the month it was asked for, even if it comes late or out of order.
- An event sent more than once, or also in `events`, shows once. `events` and loaded events are shown together.
- Loaded months are remembered while the calendar is shown. Call `controller.reloadEvents()` to load them again.
- If a load fails, a message with a retry button shows, and the month is tried again when the user comes back to it. Use `loadErrorBuilder` to show your own.
- `controller.loadedEvents`, `controller.isLoadingEvents` and `controller.eventsError` describe the month on screen, and the controller notifies its listeners when they change, so you can show the loaded events in your own list.

To let the user pick a range of days instead of one day, turn on range mode:

```dart
MarkdayCalendar(
  events: events,
  selectionMode: MarkdaySelectionMode.range,
  onRangeSelected: (start, end) {
    // end is null until the user picks the last day
  },
)
```

How taps work in range mode:

- The first tap sets the start, and `onRangeSelected` gets a null `end`.
- The second tap sets the end. If it's before the start, they swap, so `start` is always the earlier day. Tapping the start again picks just that one day (`start == end`).
- A third tap starts a new range.
- Days turned off with `isDayEnabled` can't be the start or end. A disabled day in the middle stays in the range: it looks faded inside the band, and `onRangeSelected` still reports the whole range, so skip those days yourself if you need to. If the start or end becomes disabled, the range is cleared.
- The range stays while the user moves between months, and a faded day from the month before or after can be tapped as well without changing the month.
- `onDaySelected` isn't called in range mode.
- Changing `selectionMode` clears the selection, so a range never stays drawn in single mode.

Read or set the range from code with `controller.rangeStart`, `controller.rangeEnd` and `controller.selectRange(start, end)`.

Requires Flutter 3.24 or newer.

## Contributing

markday is part of MergeFest by IMG, IIT Roorkee. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
