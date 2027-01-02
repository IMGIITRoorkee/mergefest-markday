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

To mark a submission or registration deadline instead of a timed event, pass `isDeadline: true`:

```dart
MarkdayEvent(
  title: 'Resume deadline',
  date: DateTime(2026, 12, 18, 23, 59),
  color: Colors.red,
  isDeadline: true,
)
```

Deadlines ignore `end` in layouts, search spans, `.ics` exports, and calendar links (exporting as zero-duration point markers, with `CATEGORIES:DEADLINE` in `.ics`). They appear as diamond markers on the month calendar (prioritised ahead of ordinary dots on busy days), show `Due <time>` with a flag icon in `MarkdayDayEvents`, and display a countdown (`2 days left`, `Due today`) or `Closed` badge with strikethrough styling in `MarkdayAgenda`. Pass `deadlineLabels: MarkdayDeadlineLabels(...)` to `MarkdayDayEvents`, `MarkdayAgenda`, or `MarkdayWeekView` to translate or customize the deadline strings.

To start with a day selected, pass `initialSelectedDay`. The calendar opens on that day's month unless you also set `initialMonth`, and `onDaySelected` is not called for it:

```dart
MarkdayCalendar(
  events: events,
  initialSelectedDay: DateTime.now(),
)
```

In `MarkdaySelectionMode.range` the day is not selected, because it would look like the start of a range, but the calendar still opens on its month. If you pass a `controller`, give it the day instead: `MarkdayController(initialSelectedDay: DateTime.now())`.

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
final ics = eventsToIcs(events, uidDomain: 'placement.example.com');
```

Give events a stable `id` (such as your server's event ID) so edits keep the same `.ics` `UID` instead of creating duplicate entries on re-import. Set `uidDomain` to your own domain so the `UID` is `<encoded id>@<uidDomain>` and cannot collide with another app that uses the same ID (it defaults to `markday.imgiitroorkee.in`). Events without an `id` (`null` or `""`) keep the existing hash-based `UID`. Adding an `id` to an event that was already exported without one changes its `UID` once.

One-off events export in UTC. Recurring events keep their original clock time.
For example, a local Tuesday at 02:00 imports as Tuesday at 02:00 in the
receiver's time zone (a floating time). No named time zone travels with the
file. Explicit UTC series stay in UTC, so their local display can change with
daylight saving. Calendar apps may handle floating times and DST gaps differently.

Each series has a main `VEVENT`. Skipped dates become `EXDATE` and still count
towards `COUNT`. If the first date falls outside the pattern, it becomes an
`RDATE` and the rule starts on the first matching date with one fewer occurrence
when counted. If none can occur, only the original start and exclusions remain.

Each moved session gets a separate `VEVENT` with the same `UID` as the series.
`RECURRENCE-ID` identifies the original start. `DTSTART` and, when present,
`DTEND` give the new times. `MarkdayRecurrence.fromRRule` reads the rule itself.
Apply `RDATE`, `EXDATE` and these overrides separately to recover the schedule.

If `end` is after the start, `DTEND` uses the same time format as `DTSTART`.
When the rule starts on a later date, the end keeps its clock time and day offset
like the week view, even across daylight saving changes.

Or build an "Add to Google Calendar" / "Add to Outlook" link for a single event. It ends at the event's `end`, or after `duration` if you pass one, or after 1 hour (`defaultEventDuration`) when it has neither:

```dart
final googleUri = googleCalendarLink(event);
final outlookUri = outlookCalendarLink(event);
```

Or build links for users to subscribe to a live `.ics` feed:

```dart
final feed = calendarFeedLinks(
  Uri.parse('https://example.com/placements/feed.ics'),
  name: 'Placements',
);
// feed.webcal  -> webcal://... (Apple Calendar / phones)
// feed.google  -> https://calendar.google.com/calendar/r?cid=...
// feed.outlook -> https://outlook.live.com/calendar/0/addfromweb?...
```

For a scrolling list of upcoming events grouped by day, use `MarkdayAgenda`:

```dart
MarkdayAgenda(
  events: events,
)
```
Events can have an optional `url`. Pass `onUrlTap` to `MarkdayDayEvents` or
`MarkdayAgenda` to decide how your app opens it. For example, using
[url_launcher](https://pub.dev/packages/url_launcher):

```dart
import 'package:url_launcher/url_launcher.dart';

MarkdayEvent(
  title: 'Online assessment',
  date: DateTime(2026, 12, 18, 18),
  url: Uri.parse('https://example.com/assessment'),
);

MarkdayDayEvents(
  day: selectedDay,
  events: selectedEvents,
  onUrlTap: (url) async {
    await launchUrl(url);
  },
);
```

Add `url_launcher` to your app's dependencies. The link icon is shown only
when both an event URL and `onUrlTap` are provided.
For a week with the hours down the side, use `MarkdayWeekView`:

```dart
Expanded(
  child: MarkdayWeekView(
    events: events,
    initialWeek: DateTime(2026, 12, 18), // any date in the week; defaults to this week
    hourHeight: 48,
    firstDayOfWeek: DateTime.sunday, // Monday by default, as in MarkdayCalendar
    onEventTap: (event, start) {
      // start is when the tapped occurrence starts
    },
    onMoreTap: (day, events) {
      // a "+2" was tapped: show all the day's events
    },
  ),
)
```

- It scrolls through the day by itself, so give it a bounded height, as with `Expanded` here. Inside another scrolling list it is 480 pixels tall (`MarkdayWeekView.defaultHeight`).
- It opens about an hour before now if today is in the week, and at 8 in the morning if not. The "Today" button in its header, the same one as in the month calendar, goes back to this week and to that time.
- Each event runs from its `date` to its `end`. One without an `end`, or shorter than 15 minutes, is drawn as 15 minutes.
- Events that overlap sit side by side. If a day is too narrow for all of them, as on a phone, the rest become a "+N" block.
- Events that last 24 hours or more go in a strip above the hours, as bars laid out like the month's, so they don't fill each day from top to bottom. The 24 hours are counted on the clock, from `date` to `end`, so daylight saving can't move an event. Shorter events stay in the hours, even when they go over midnight, like a talk from 10 pm to 2 am.
- The strip shows up to 4 lines, or 2 when the week view is narrower than 600 pixels, as on a phone. If there are more, the last line has a "+N" under each day, which calls `onMoreTap` like the "+N" in the hours.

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

### Move one occurrence

Key `rescheduled` by the exact original date and time. Use a local key for a
local series and a UTC key for a UTC series. Mismatched keys are ignored.
Here the Dec 28 interview moves to Jan 2 at 2 PM. Jan 4 stays at 9 AM.

```dart
final original = DateTime(2026, 12, 28, 9);
final rule = MarkdayRecurrence(
  frequency: MarkdayFrequency.weekly,
  count: 3,
  rescheduled: {original: DateTime(2027, 1, 2, 14)},
);
final interviews = MarkdayEvent(
  title: 'Mock interview',
  date: DateTime(2026, 12, 21, 9),
  recurrence: rule,
);
```

Use the same key to move it again. Remove that key to restore it
(`rule.copyWith(rescheduled: {})` clears all moves). The original schedule
determines `count`, `until` and `skipDates`. A skipped or nonexistent start
cannot be moved. A valid start can move past `until` or onto another session.

`occurrenceDetailsBetween(interviews, DateTime(2027), DateTime(2027, 1, 31))`
returns both January sessions. Each `MarkdayOccurrence` has the original
`event`, its `originalStart` and the actual `start` and `end`. Use
`MarkdayCalendar.onOccurrencesSelected` or `MarkdayAgenda.occurrenceBuilder`
to tell sessions apart even when they land at the same time.

`MarkdayRecurrence.fromRRule('FREQ=WEEKLY;BYDAY=TU,TH;COUNT=10', start: date)` reads the same rules from iCalendar's RRULE format.

### Control the calendar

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
The calendar calls `controller.setWeekFormat` for you.

```dart
MarkdayCalendar(
  controller: controller,
  events: events,
  format: showWeek ? MarkdayFormat.week : MarkdayFormat.month,
)
```

- Collapsing focuses the selected day if it belongs to the displayed month,
  including a day set with `initialSelectedDay`. Otherwise it focuses today
  if it's in that month, then the 1st as a fallback.
- `controller.weekStart` follows `firstDayOfWeek` and is null in month format.
  A swipe, the header arrows, `nextWeek()` and `previousWeek()` move by a week.
  A week is reachable if any day is within the month limits.
- The keyboard arrows move by one day or seven days. Page Up and Page Down
  move by one month. The row follows the focus without changing the selection.
  Home and the Today button return to today's week.
- `controller.showDay(day)` brings a date into view without selecting it.
  `controller.weekFocus` is the date that anchors the row in week format.
- `selectDay()` focuses the chosen date. `month` is the first of the focused
  month. `showMonth()`, `nextMonth()` and `previousMonth()` show the week
  containing the 1st of the target month.
- A week spanning two months shows both month names and years. Expanding
  opens the focused month. For example, collapse on 30 December 2026 and
  expand to return to December, or tap 2 January first to open January 2027.

### Scroll through consecutive months

Give `MarkdayContinuousCalendar` a bounded height and a **dedicated controller**.
Do not share it with a `MarkdayCalendar`. The continuous view sets the controller
to month format, applies its own month limits and clears those limits when
detached. Sharing would also change the other calendar's settings.

The list builds weeks as you scroll. A week crossing two months appears once,
under the month of its last in-range day. This is also the month shown in the
header when that week reaches the top.

```dart
final controller = MarkdayController(initialMonth: DateTime(2026, 12));

Expanded(
  child: MarkdayContinuousCalendar(
    controller: controller,
    firstMonth: DateTime(2026, 10),
    lastMonth: DateTime(2027, 3),
    events: events,
  ),
)
```

`controller.showMonth(DateTime(2027, 1))` brings the week containing January 1
to the top. Scrolling leaves the selected day alone. Tapping a day selects it
without moving the list. Use `controller.selectVisibleDay(day)` to do the same
from code. See the **Continuous** tab in the example app.

### Load events by month

If your events come from a server, give an `eventLoader` instead of loading them all first.
It receives the first and last day of the focused month's full grid, including
days from adjacent months. Week format uses the same cache, so moving between
weeks in that month or expanding the calendar needs no extra request.
For example, with Monday as the first weekday, the December 2026 grid ends
on 3 January 2027. Its request already covers events on 2 January.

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

To find events by text, use `searchEvents`. It returns each match with the date that occurrence starts, soonest first:

```dart
final matches = searchEvents(
  events,
  'acme interview',
  firstDay: DateTime.now(),
  lastDay: DateTime.now().add(const Duration(days: 365)),
);
for (final match in matches) {
  print('${match.event.title} on ${match.date}');
}
```

- Every word has to appear in the title or description, ignoring case and in any order, as the start of a word: "acme interview" finds "Acme Corp interviews", but "oa" doesn't find "board".
- A recurring event is found at each of its occurrences in the range. A multi-day event is found once, at its start, even if it started before `firstDay`.
- A query with no words finds nothing.

To display events across a horizontal date axis with one pinned row per group (`MarkdayEvent.group`), use `MarkdayTimeline`:

```dart
MarkdayTimeline(
  events: events,
  onEventTap: (event, day) {
    // day is the tapped occurrence date
  },
)
```

- Named groups are ordered by their earliest upcoming event (or `groupOrder` if given), and events with `group == null` appear in a bottom `Other` row.
- Supports diagonal scrolling with pinned group labels and date headers, two-finger pinch and Ctrl/Cmd + scroll wheel zoom, light/dark themes, and RTL layouts.

To show all twelve months of a year at once with dots on days that have events, use `MarkdayYear`:

```dart
MarkdayYear(
  events: events,
  onMonthSelected: (month) {
    controller.showMonth(month);
  },
)
```

- Marks single-day, multi-day and recurring events, highlights today, and switches years from the header.
- `onMonthSelected` receives the first day of the tapped month (`DateTime(year, month)`), so you can jump straight to that month in a `MarkdayCalendar`.

Requires Flutter 3.24 or newer.

To mark a whole-day event instead of a timed one, pass `isAllDay: true`:

```dart
MarkdayEvent(
  title: 'Campus placement holiday',
  date: DateTime(2026, 12, 18),
  isAllDay: true,
)
```

- All-day events appear ahead of timed events in `MarkdayDayEvents` and `MarkdayAgenda` with `'All day'` (pass `allDayLabel` to `MarkdayDayEvents`, `MarkdayAgenda`, or `MarkdayWeekView` to translate or customize it), and appear in the strip above `MarkdayWeekView`.
- All-day dates keep their calendar year, month, and day without shifting between local time and UTC. Just like timed events, an `end` at exact midnight (`00:00`) finishes at the close of the previous day (so `DateTime(2026, 12, 24)` to `DateTime(2026, 12, 26)` covers Dec 24–25, whereas `DateTime(2026, 12, 26, 23, 59)` or `DateTime(2026, 12, 27)` covers through Dec 26). Ignored when `isDeadline` is `true`.
- `eventsToIcs` exports single-day, multi-day, and recurring all-day events with `VALUE=DATE` (and exclusive `DTEND`), and `googleCalendarLink` / `outlookCalendarLink` build date-only links.

## Contributing

markday is part of MergeFest by IMG, IIT Roorkee. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT

