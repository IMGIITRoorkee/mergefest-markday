// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';

import 'ics_download.dart';
import 'sample_events.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'markday example',
      // ignore: deprecated_member_use
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // English comes first so that other languages fall back to it.
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
        Locale('fa'),
        Locale('he'),
        Locale('ur'),
      ],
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

  void _exportIcs() {
    final ics = eventsToIcs(_events);
    downloadIcsFile('placement-events.ics', ics);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('markday example'),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilledButton.tonalIcon(
                onPressed: _exportIcs,
                icon: const Icon(Icons.download),
                label: const Text('Export .ics'),
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Calendar'),
              Tab(text: 'Agenda'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Align(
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
                      MarkdayDayEvents(
                        day: _selectedDay!,
                        events: _selectedEvents,
                      ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: MarkdayAgenda(
                  events: _events,
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
