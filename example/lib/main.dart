// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';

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
  late final MarkdayController _controller;

  bool _disableSundays = false;

  @override
  void initState() {
    super.initState();
    _controller = MarkdayController()..addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    super.dispose();
  }

  void _onControllerChanged() => setState(() {});

  List<MarkdayEvent> _eventsFor(DateTime day) {
    return _events
        .where(
          (e) =>
              e.date.year == day.year &&
              e.date.month == day.month &&
              e.date.day == day.day,
        )
        .toList();
  }

  void _jumpToNextUpcomingEvent() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final upcomingDays = _events
        .map((e) => DateTime(e.date.year, e.date.month, e.date.day))
        .where((day) => !day.isBefore(today))
        .where((day) => !_disableSundays || day.weekday != DateTime.sunday)
        .toSet()
        .toList()
      ..sort();

    if (upcomingDays.isEmpty) return;

    final current = _controller.selectedDay;
    final nextDay = current == null
        ? upcomingDays.first
        : upcomingDays.firstWhere(
            (day) => day.isAfter(current),
            orElse: () => upcomingDays.first,
          );

    _controller.selectDay(nextDay);
  }

  @override
  Widget build(BuildContext context) {
    final selectedDay = _controller.selectedDay;

    return Scaffold(
      appBar: AppBar(title: const Text('markday example')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: _jumpToNextUpcomingEvent,
                    child: const Text('Next upcoming event'),
                  ),
                  if (selectedDay != null)
                    OutlinedButton(
                      onPressed: _controller.clearSelection,
                      child: const Text('Clear selection'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              MarkdayCalendar(
                events: _events,
                controller: _controller,
                isDayEnabled: (day) =>
                    !_disableSundays || day.weekday != DateTime.sunday,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Disable Sundays'),
                value: _disableSundays,
                onChanged: (value) => setState(() {
                  _disableSundays = value;
                }),
              ),
              const Divider(height: 32),
              if (selectedDay == null)
                const Text('Tap a day or jump to the next event.')
              else
                MarkdayDayEvents(
                  day: selectedDay,
                  events: _eventsFor(selectedDay),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
