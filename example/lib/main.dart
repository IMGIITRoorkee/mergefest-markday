// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'sample_events.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  Locale _locale = const Locale('en');

  void _toggleLocale() {
    setState(() {
      _locale = _locale.languageCode == 'en'
          ? const Locale('hi')
          : const Locale('en');
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'markday example',
      locale: _locale,
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B435E)),
      ),
      home: ExamplePage(
        locale: _locale,
        onToggleLocale: _toggleLocale,
      ),
    );
  }
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({
    super.key,
    required this.locale,
    required this.onToggleLocale,
  });

  final Locale locale;
  final VoidCallback onToggleLocale;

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
      appBar: AppBar(
        title: const Text('markday example'),
        actions: [
          TextButton.icon(
            onPressed: widget.onToggleLocale,
            icon: const Icon(Icons.language),
            label: Text(
              widget.locale.languageCode == 'en' ? 'हिन्दी' : 'English',
            ),
          ),
        ],
      ),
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
