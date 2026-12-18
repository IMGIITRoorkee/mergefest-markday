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

### Show one week

The calendar defaults to `MarkdayFormat.month`. Change `format` when you rebuild
to animate between a full month and one row without losing the selection.

```dart
MarkdayCalendar(
  controller: controller,
  events: events,
  format: showWeek ? MarkdayFormat.week : MarkdayFormat.month,
)
```

- Collapsing focuses the selected day if it belongs to the displayed month,
  otherwise today if it's in that month, otherwise the 1st.
- `controller.weekStart` follows `firstDayOfWeek` and is null in month format.
  The arrows, `nextWeek()` and `previousWeek()` move the focus by seven days.
  A week is reachable if any day is within the month limits.
- `selectDay()` focuses the chosen date. `month` is the first of the focused
  month. `showMonth()`, `nextMonth()` and `previousMonth()` show the week
  containing the 1st of the target month.
- A week spanning two months shows both month names and years. Expanding
  opens the focused month. For example, collapse on 30 December 2026 and
  expand to return to December, or tap 2 January first to open January 2027.

### Load events by month

If your events come from a server, give an `eventLoader` instead of loading them all first.
It receives the first and last day of the focused month's full grid, including
days from adjacent months. Week format uses the same cache, so moving between
weeks in that month or expanding the calendar needs no extra request.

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

Requires Flutter 3.24 or newer.

## Contributing

markday is part of MergeFest by IMG, IIT Roorkee. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
