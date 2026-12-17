// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';
import 'package:url_launcher/url_launcher.dart';

import 'add_event_dialog.dart';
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
  var _events = sampleEvents(DateTime.now());
  var _weekEvents = busyWeekEvents(DateTime.now());
  MarkdayEvent? _lastAdded;
  late final MarkdayController _controller;

  bool _disableSundays = false;
  bool _showWeek = false;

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

  bool _coversDay(MarkdayEvent event, DateTime target) {
    final end = event.end;
    if (end == null || !end.isAfter(event.date)) {
      return occurrencesBetween(event, target, target).isNotEmpty;
    }
    final isEndMidnight = end.hour == 0 &&
        end.minute == 0 &&
        end.second == 0 &&
        end.millisecond == 0 &&
        end.microsecond == 0;
    final startDay =
        DateTime.utc(event.date.year, event.date.month, event.date.day);
    final endDay = DateTime.utc(end.year, end.month, end.day);
    final lastOffset =
        endDay.difference(startDay).inDays - (isEndMidnight ? 1 : 0);
    if (lastOffset <= 0) {
      return occurrencesBetween(event, target, target).isNotEmpty;
    }
    final queryStart =
        DateTime(target.year, target.month, target.day - lastOffset);
    return occurrencesBetween(event, queryStart, target).isNotEmpty;
  }

  List<MarkdayEvent> _eventsFor(DateTime day) {
    final target = DateTime(day.year, day.month, day.day);
    return _events.where((e) => _coversDay(e, target)).toList();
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

  Future<void> _addEvent() async {
    final event = await showDialog<MarkdayEvent>(
      context: context,
      builder: (context) => AddEventDialog(
        initialDate: _controller.selectedDay ?? DateTime.now(),
      ),
    );
    if (event == null || !mounted) return;

    setState(() {
      _events = [..._events, event];
      _weekEvents = [..._weekEvents, event];
      _lastAdded = event;
    });

    final day = DateTime(event.date.year, event.date.month, event.date.day);
    if (!_disableSundays || day.weekday != DateTime.sunday) {
      _controller.selectDay(day);
    }
  }

  void _exportIcs() {
    final ics = eventsToIcs(_events);
    downloadIcsFile('placement-events.ics', ics);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        floatingActionButton: FloatingActionButton(
          onPressed: _addEvent,
          tooltip: 'Add event',
          child: const Icon(Icons.add),
        ),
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
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: SegmentedButton(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Month')),
                      ButtonSegment(value: true, label: Text('Week')),
                    ],
                    selected: {_showWeek},
                    onSelectionChanged: (selected) =>
                        setState(() => _showWeek = selected.single),
                  ),
                ),
                // The week view scrolls by itself, so it's not in the list
                // that the month is in.
                Expanded(child: _showWeek ? _buildWeek() : _buildMonth()),
              ],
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

  Widget _buildWeek() {
    return Padding(
      // Keeps the last hours clear of the add button.
      padding: const EdgeInsets.only(bottom: 80),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: MarkdayWeekView(
            // A new key makes it open at the week of the event just added.
            key: ObjectKey(_lastAdded),
            initialWeek: _lastAdded?.date,
            events: _weekEvents,
            onEventTap: (event, start) => _showDay(start, [event]),
            onMoreTap: _showDay,
          ),
        ),
      ),
    );
  }

  void _showDay(DateTime day, List<MarkdayEvent> events) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: MarkdayDayEvents(
            day: day,
            events: events,
            eventBuilder: (context, event) =>
                _buildEventTile(context, event, day: day),
          ),
        ),
      ),
    );
  }

  Widget _buildMonth() {
    final selectedDay = _controller.selectedDay;

    return Align(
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
                eventBuilder: (context, event) =>
                    _buildEventTile(context, event, day: selectedDay),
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
