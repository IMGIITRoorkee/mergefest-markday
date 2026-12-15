// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

import 'sample_events.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'markday example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B435E)),
      ),
      home: const ExamplePage(),
    );
  }
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({super.key});

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  final _events = sampleEvents(DateTime.now());

  bool _disableSundays = false;
  DateTime? _selectedDay;
  List<MarkdayEvent> _selectedEvents = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('markday example')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              MarkdayCalendar(
                events: _events,
                isDayEnabled: (day) =>
                    !_disableSundays || day.weekday != DateTime.sunday,
                onDaySelected: (day, events) {
                  setState(() {
                    _selectedDay = day;
                    _selectedEvents = events;
                  });
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Disable Sundays'),
                value: _disableSundays,
                onChanged: (value) => setState(() {
                  _disableSundays = value;
                  // The calendar drops a selection that is now disabled, so
                  // drop the details shown for it too.
                  if (value && _selectedDay?.weekday == DateTime.sunday) {
                    _selectedDay = null;
                    _selectedEvents = [];
                  }
                }),
              ),
              const Divider(height: 32),
              if (_selectedDay == null)
                const Text('Tap a day to see its events.')
              else
                DayEvents(day: _selectedDay!, events: _selectedEvents),
            ],
          ),
        ),
      ),
    );
  }
}

class DayEvents extends StatelessWidget {
  const DayEvents({super.key, required this.day, required this.events});

  final DateTime day;
  final List<MarkdayEvent> events;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final sorted = [...events]..sort((a, b) => a.date.compareTo(b.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.formatFullDate(day),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (sorted.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Nothing on this day.'),
          ),
        for (final event in sorted)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 6, backgroundColor: event.color),
            title: Text(event.title),
            subtitle: Text([
              localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.date)),
              if (event.description != null) event.description!,
            ].join(' · ')),
          ),
      ],
    );
  }
}
