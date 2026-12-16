// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';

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
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // English comes first so that other languages fall back to it.
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('ar'),
        Locale('fa'),
        Locale('he'),
        Locale('ur'),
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
  bool _disableSundays = false;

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
                MarkdayDayEvents(day: _selectedDay!, events: _selectedEvents),
            ],
          ),
        ),
      ),
    );
  }
}
