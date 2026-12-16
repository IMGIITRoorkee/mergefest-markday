# markday

A Flutter month calendar that puts a coloured dot under each day that has events, such as tests, online assessments and interviews.

[Try the example in your browser](https://imgiitroorkee.github.io/mergefest-markday/)

## Where it's going

markday is being built to show upcoming tests, online assessments and interviews in IIT Roorkee's placement app, made by IMG. The better it gets during MergeFest, the sooner students going through placements will be using what you built.

## Usage

```yaml
dependencies:
  markday:
    git: [https://github.com/IMGIITRoorkee/mergefest-markday](https://github.com/IMGIITRoorkee/mergefest-markday)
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

Requires Flutter 3.24 or newer.

## Contributing

markday is part of MergeFest by IMG, IIT Roorkee. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
