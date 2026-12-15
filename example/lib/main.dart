// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';
import 'package:url_launcher/url_launcher.dart';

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
                onDaySelected: (day, events) {
                  setState(() {
                    _selectedDay = day;
                    _selectedEvents = events;
                  });
                },
              ),
              const Divider(height: 32),
              if (_selectedDay == null)
                const Text('Tap a day to see its events.')
              else
                MarkdayDayEvents(
                  day: _selectedDay!,
                  events: _selectedEvents,
                  eventBuilder: _buildEventTile,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventTile(BuildContext context, MarkdayEvent event) {
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(event.date));

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 6,
        backgroundColor: event.color ?? Theme.of(context).colorScheme.primary,
      ),
      title: Text(event.title),
      subtitle: Text(
        [time, if (event.description != null) event.description!].join(' · '),
      ),
      trailing: PopupMenuButton<Uri>(
        tooltip: 'Add to calendar',
        icon: const Icon(Icons.event_available),
        onSelected: (uri) =>
            launchUrl(uri, mode: LaunchMode.externalApplication),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: googleCalendarLink(event),
            child: const Text('Add to Google Calendar'),
          ),
          PopupMenuItem(
            value: outlookCalendarLink(event),
            child: const Text('Add to Outlook'),
          ),
        ],
      ),
    );
  }
}
