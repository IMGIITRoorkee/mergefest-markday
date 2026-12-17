import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ics_download.dart';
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
    final target = DateTime(day.year, day.month, day.day);
    return _events
        .where((e) => occurrencesBetween(e, target, target).isNotEmpty)
        .toList();
  }

  void _jumpToNextUpcomingEvent() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final horizon = DateTime(today.year + 1, today.month, today.day);
    final upcomingDays = _events
        .expand((e) => occurrencesBetween(e, today, horizon))
        .map((d) => DateTime(d.year, d.month, d.day))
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

  void _exportIcs() {
    final ics = eventsToIcs(_events);
    downloadIcsFile('placement-events.ics', ics);
  }

  @override
  Widget build(BuildContext context) {
    final selectedDay = _controller.selectedDay;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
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
                      onChanged: (value) {
                        setState(() {
                          _disableSundays = value;
                          if (value &&
                              _controller.selectedDay?.weekday ==
                                  DateTime.sunday) {
                            _controller.clearSelection();
                          }
                        });
                      },
                    ),
                    const Divider(height: 32),
                    if (selectedDay == null)
                      const Text('Tap a day or jump to the next event.')
                    else
                      MarkdayDayEvents(
                        day: selectedDay,
                        events: _eventsFor(selectedDay),
                        eventBuilder: (context, event) =>
                            _buildEventTile(context, event, day: selectedDay),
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
                  eventBuilder: (context, event, day) =>
                      _buildEventTile(context, event, day: day),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventTile(
    BuildContext context,
    MarkdayEvent event, {
    DateTime? day,
  }) {
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(event.date));
    final linkEvent = day == null || event.recurrence == null
        ? event
        : MarkdayEvent(
            title: event.title,
            date: (event.date.isUtc ? DateTime.utc : DateTime.new)(
              day.year,
              day.month,
              day.day,
              event.date.hour,
              event.date.minute,
              event.date.second,
            ),
            color: event.color,
            description: event.description,
          );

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
            value: googleCalendarLink(linkEvent),
            child: const Text('Add to Google Calendar'),
          ),
          PopupMenuItem(
            value: outlookCalendarLink(linkEvent),
            child: const Text('Add to Outlook'),
          ),
        ],
      ),
    );
  }
}
