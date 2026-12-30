import 'dart:convert';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';
import 'package:url_launcher/url_launcher.dart';

import 'add_event_dialog.dart';
import 'event_count_label.dart';
import 'event_search_delegate.dart';
import 'ics_download.dart';
import 'ics_fetch.dart';
import 'reschedule_demo.dart';
import 'sample_events.dart';
import 'server_demo.dart';

DateTime? _resolveIcsTimezone(String tzid, DateTime wallTime) {
  const windowsToIana = <String, String>{
    'Eastern Standard Time': 'America/New_York',
  };

  final normalized = tzid.trim();
  final locationId = windowsToIana[normalized] ?? normalized;

  try {
    final location = tz.getLocation(locationId);

    final zoned = tz.TZDateTime(
      location,
      wallTime.year,
      wallTime.month,
      wallTime.day,
      wallTime.hour,
      wallTime.minute,
      wallTime.second,
    );

    return zoned.toUtc();
  } catch (_) {
    return null;
  }
}

void main() {
  tzdata.initializeTimeZones();
  runApp(const ExampleApp());
}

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
        Locale('hi'),
        Locale('ar'),
        Locale('fa'),
        Locale('he'),
        Locale('ur'),
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B435E)),
      ),
      // Follows the device's light or dark setting.
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B435E),
          brightness: Brightness.dark,
        ),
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

enum _CalendarView { month, week, hourly }

class _ExamplePageState extends State<ExamplePage>
    with SingleTickerProviderStateMixin {
  final _sampleEvents = sampleEvents(DateTime.now());
  var _addedEvents = <MarkdayEvent>[];
  var _importedEvents = <MarkdayEvent>[];
  final _icsUrlController = TextEditingController();
  var _isImportingIcs = false;
  var _icsStatus = '';
  MarkdayEvent? _lastAdded;
  late final MarkdayController _controller;
  final _continuous = MarkdayController(initialSelectedDay: DateTime.now());
  late final TabController _tabController;

  bool _disableSundays = false;
  bool _showEvents = true;
  _CalendarView _view = _CalendarView.month;
  bool _pickRange = false;

  /// The sample events, or none when they're hidden in the settings drawer.
  List<MarkdayEvent> get _visibleEvents => [
        if (_showEvents) ..._sampleEvents,
        ..._addedEvents,
        ..._importedEvents,
      ];

  @override
  void initState() {
    super.initState();
    // Start with today selected, so its events show on the first frame.
    _controller = MarkdayController(initialSelectedDay: DateTime.now())
      ..addListener(_onControllerChanged);
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _icsUrlController.dispose();
    _tabController.dispose();
    _continuous.dispose();
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    super.dispose();
  }

  void _onControllerChanged() => setState(() {});

  void _jumpToNextUpcomingEvent() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final horizon = DateTime(today.year + 1, today.month, today.day);
    final upcomingDays = _visibleEvents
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
      _addedEvents = [..._addedEvents, event];
      _lastAdded = event;
    });

    final day = DateTime(event.date.year, event.date.month, event.date.day);
    if (!_disableSundays || day.weekday != DateTime.sunday) {
      _controller.selectDay(day);
    }
  }

  /// Opens the search, and shows the day of the event the user picks.
  Future<void> _search(BuildContext context) async {
    final match = await showSearch(
      context: context,
      delegate: EventSearchDelegate(_visibleEvents),
    );
    if (match == null || !mounted) return;
    _tabController.animateTo(0);
    // Both calendar formats show the selection. The hourly schedule doesn't.
    if (_view == _CalendarView.hourly) {
      setState(() => _view = _CalendarView.month);
    }
    _controller.selectDay(match.date);
  }

  void _exportIcs() {
    final ics = eventsToIcs(_visibleEvents);
    downloadIcsFile('placement-events.ics', ics);
  }

  Future<void> _importIcsUrl() async {
    final text = _icsUrlController.text.trim();
    if (text.isEmpty) {
      setState(() => _icsStatus = 'Enter an iCalendar URL.');
      return;
    }

    Uri url;
    try {
      url = Uri.parse(text);
    } on FormatException {
      setState(() => _icsStatus = 'Enter a valid iCalendar URL.');
      return;
    }
    if (!url.hasScheme ||
        (url.scheme != 'http' && url.scheme != 'https') ||
        url.host.isEmpty) {
      setState(
        () => _icsStatus = 'Enter a valid http:// or https:// iCalendar URL.',
      );
      return;
    }

    setState(() {
      _isImportingIcs = true;
      _icsStatus = 'Fetching calendar...';
    });
    try {
      final content = await fetchIcsUrl(url);
      if (!mounted) return;
      _applyIcsContent(content);
      _icsUrlController.clear();
    } catch (error) {
      if (!mounted) return;
      _icsUrlController.clear();
      setState(() {
        _icsStatus = error is FormatException
            ? error.message
            : 'Could not fetch the calendar.';
      });
    } finally {
      if (mounted) setState(() => _isImportingIcs = false);
    }
  }

  Future<void> _importIcsFile() async {
    setState(() {
      _isImportingIcs = true;
      _icsStatus = 'Selecting calendar file...';
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['ics', 'ical'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _icsStatus = 'No calendar file selected.');
        return;
      }
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        if (mounted) {
          setState(() => _icsStatus = 'Could not read the selected file.');
        }
        return;
      }
      final content = utf8.decode(bytes, allowMalformed: false);
      if (!mounted) return;
      _applyIcsContent(content);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _icsStatus = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _icsStatus = 'Could not read the calendar file.');
    } finally {
      if (mounted) setState(() => _isImportingIcs = false);
    }
  }

  void _applyIcsContent(String content) {
    try {
      final parsed = parseIcs(
        content,
        timezoneResolver: _resolveIcsTimezone,
      );
      setState(() {
        _importedEvents = parsed.events;
        if (parsed.diagnostics.isEmpty) {
          _icsStatus =
              'Imported ${parsed.events.length} calendar ${parsed.events.length == 1 ? 'event' : 'events'}.';
        } else {
          final eventCount = parsed.events.length;
          final diagnosticCount = parsed.diagnostics.length;
          final firstDiagnostic = parsed.diagnostics.first.message;

          _icsStatus =
              'Imported $eventCount ${eventCount == 1 ? 'event' : 'events'}. '
              '$firstDiagnostic';

          if (diagnosticCount > 1) {
            _icsStatus +=
                ' (+ ${diagnosticCount - 1} more issue${diagnosticCount == 2 ? '' : 's'}).';
          }
        }
      });
    } on IcsParseException catch (error) {
      setState(() => _icsStatus = error.message);
    }
  }

  Map<String, Uri> _feedLinks() {
    final feedUrl = Uri.base.scheme == 'https'
        ? Uri.base.resolve('sample-feed.ics')
        : Uri.parse(
            'https://imgiitroorkee.github.io/mergefest-markday/sample-feed.ics',
          );
    final links = calendarFeedLinks(feedUrl, name: 'markday sample placements');
    return {
      'Apple Calendar / Phone (webcal)': links.webcal,
      'Google Calendar': links.google,
      'Outlook': links.outlook,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _addEvent,
        tooltip: 'Add event',
        child: const Icon(Icons.add),
      ),
      appBar: AppBar(
        title: const Text('markday example'),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Search events',
              onPressed: () => _search(context),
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
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'Settings',
              onPressed: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Calendar'),
            Tab(text: 'Continuous'),
            Tab(text: 'Year'),
            Tab(text: 'From a server'),
            Tab(text: 'Timeline'),
          ],
        ),
      ),
      endDrawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Settings',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              SwitchListTile(
                title: const Text('Show sample events'),
                value: _showEvents,
                onChanged: (value) => setState(() => _showEvents = value),
              ),
              SwitchListTile(
                title: const Text('Disable Sundays'),
                value: _disableSundays,
                onChanged: (value) => setState(() {
                  _disableSundays = value;
                }),
              ),
              SwitchListTile(
                title: const Text('Pick a range'),
                value: _pickRange,
                onChanged: (value) => setState(() {
                  _pickRange = value;
                  _controller.clearSelection();
                }),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Import external calendar',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _icsUrlController,
                  obscureText: false,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'iCalendar URL',
                    hintText: 'https://.../calendar.ics',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _importIcsUrl(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: _isImportingIcs ? null : _importIcsUrl,
                        child: const Text('Import URL'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isImportingIcs ? null : _importIcsFile,
                        child: const Text('Import file'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isImportingIcs)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: LinearProgressIndicator(),
                ),
              if (_icsStatus.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(_icsStatus),
                ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Subscribe to feed',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final entry in _feedLinks().entries)
                ListTile(
                  leading: const Icon(Icons.rss_feed),
                  title: Text(entry.key),
                  onTap: () => launchUrl(
                    entry.value,
                    mode: LaunchMode.externalApplication,
                  ),
                ),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: SegmentedButton<_CalendarView>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: _CalendarView.month,
                      label: Text('Month'),
                    ),
                    ButtonSegment(
                      value: _CalendarView.week,
                      label: Text('Week'),
                    ),
                    ButtonSegment(
                      value: _CalendarView.hourly,
                      label: Text('Hourly'),
                    ),
                  ],
                  selected: {_view},
                  onSelectionChanged: (selected) =>
                      setState(() => _view = selected.single),
                ),
              ),
              // The hourly schedule has its own scroll view.
              Expanded(
                child: _view == _CalendarView.hourly
                    ? _buildWeek()
                    : _buildCalendar(),
              ),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                child: MarkdayContinuousCalendar(
                  eventCountLabel: eventCountLabelOf(context),
                  controller: _continuous,
                  firstMonth: DateTime(DateTime.now().year - 1),
                  lastMonth: DateTime(DateTime.now().year + 1, 12),
                  events: _visibleEvents,
                  isDayEnabled: (day) =>
                      !_disableSundays || day.weekday != DateTime.sunday,
                  onDaySelected: _showDay,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: MarkdayYear(
                events: _visibleEvents,
                padding: const EdgeInsets.all(16),
                onMonthSelected: (month) {
                  setState(() => _view = _CalendarView.month);
                  _controller.showMonth(month);
                  _tabController.animateTo(0);
                },
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: const ServerDemoPage(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: MarkdayTimeline(
              events: _visibleEvents,
              onEventTap: (event, day) {
                final formatted =
                    MaterialLocalizations.of(context).formatMediumDate(day);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('${event.title} · $formatted')),
                  );
              },
            ),
          ),
        ],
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
            events: _visibleEvents,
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

  void _showMonthName(DateTime month) {
    final name = MaterialLocalizations.of(context).formatMonthYear(month);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Showing $name'),
        duration: const Duration(seconds: 1),
      ));
  }

  Widget _buildCalendar() {
    final hasSelection =
        _controller.selectedDay != null || _controller.rangeStart != null;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        // The calendar scrolls away to give the agenda more room,
        // which it needs on short screens.
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.tonal(
                              onPressed: _jumpToNextUpcomingEvent,
                              child: const Text('Next upcoming event'),
                            ),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const RescheduleDemo(),
                                ),
                              ),
                              child: const Text('Reschedule demo'),
                            ),
                            if (hasSelection)
                              OutlinedButton(
                                onPressed: _controller.clearSelection,
                                child: const Text('Clear selection'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        MarkdayCalendar(
                          eventCountLabel: eventCountLabelOf(context),
                          format: _view == _CalendarView.week
                              ? MarkdayFormat.week
                              : MarkdayFormat.month,
                          autofocus: true,
                          events: _visibleEvents,
                          controller: _controller,
                          onMonthChanged: _showMonthName,
                          isDayEnabled: (day) =>
                              !_disableSundays ||
                              day.weekday != DateTime.sunday,
                          selectionMode: _pickRange
                              ? MarkdaySelectionMode.range
                              : MarkdaySelectionMode.single,
                        ),
                        const SizedBox(height: 12),
                        const _EventLegend(),
                        if (_pickRange) ...[
                          const SizedBox(height: 12),
                          _buildRangeSummary(context),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                ],
              ),
            ),
            // Tapping a day scrolls the agenda to it, and scrolling
            // the agenda brings the day at the top into view.
            SliverFillRemaining(
              child: MarkdayAgenda(
                events: _visibleEvents,
                controller: _controller,
                // Leaves room for the add button under the last day.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                eventBuilder: (context, event, day) =>
                    _buildEventTile(context, event, day: day),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRangeSummary(BuildContext context) {
    final start = _controller.rangeStart;
    final end = _controller.rangeEnd;
    final localizations = MaterialLocalizations.of(context);
    if (start == null) return const Text('Tap the first day of the range.');
    if (end == null) {
      return Text(
        'From ${localizations.formatMediumDate(start)}. '
        'Now tap the last day.',
      );
    }
    final count =
        _visibleEvents.expand((e) => occurrencesBetween(e, start, end)).length;
    final days = (end.difference(start).inHours / 24).round() + 1;
    // round() because a day can be 23 or 25 hours around daylight saving.
    return Text(
      '${localizations.formatMediumDate(start)} to '
      '${localizations.formatMediumDate(end)}: '
      '$days ${days == 1 ? 'day' : 'days'}, '
      '$count ${count == 1 ? 'event' : 'events'}.',
    );
  }

  Widget _buildEventTile(
    BuildContext context,
    MarkdayEvent event, {
    required DateTime day,
  }) {
    final localizations = MaterialLocalizations.of(context);
    final linkEvent =
        event.recurrence == null ? event : _occurrenceOn(event, day);
    final start = linkEvent.date;
    final end = linkEvent.end;
    final startTime =
        localizations.formatTimeOfDay(TimeOfDay.fromDateTime(start));
    bool isAtMidnight(DateTime d) =>
        d.hour == 0 &&
        d.minute == 0 &&
        d.second == 0 &&
        d.millisecond == 0 &&
        d.microsecond == 0;
    final String time;
    if (end != null && !DateUtils.isSameDay(day, start)) {
      time = '${localizations.formatShortMonthDay(start)} – '
          '${localizations.formatShortMonthDay(end.subtract(const Duration(microseconds: 1)))}';
    } else if (end != null && end.isAfter(start)) {
      final lastDay = end.subtract(const Duration(microseconds: 1));
      if (DateUtils.isSameDay(start, lastDay)) {
        if (isAtMidnight(start) && isAtMidnight(end)) {
          time = localizations.formatShortMonthDay(start);
        } else {
          final endTime =
              localizations.formatTimeOfDay(TimeOfDay.fromDateTime(end));
          time = '$startTime – $endTime';
        }
      } else if (isAtMidnight(end)) {
        if (isAtMidnight(start)) {
          time = '${localizations.formatShortMonthDay(start)} – '
              '${localizations.formatShortMonthDay(lastDay)}';
        } else {
          time = '$startTime – ${localizations.formatShortMonthDay(lastDay)}';
        }
      } else {
        final endTime =
            localizations.formatTimeOfDay(TimeOfDay.fromDateTime(end));
        time = '$startTime – ${localizations.formatShortMonthDay(end)}, '
            '$endTime';
      }
    } else {
      time = startTime;
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: linkEvent.url == null
          ? null
          : () => launchUrl(
                linkEvent.url!,
                mode: LaunchMode.externalApplication,
              ),
      leading: CircleAvatar(
        radius: 6,
        backgroundColor: ensureVisibleColor(
          event.color ?? Theme.of(context).colorScheme.primary,
          Theme.of(context).colorScheme.surface,
        ),
      ),
      title: Text(event.title),
      subtitle: Text(
        [time, if (event.description != null) event.description!].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (event.url != null)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Tooltip(
                message: 'Event link',
                child: Icon(Icons.link),
              ),
            ),
          PopupMenuButton<Uri>(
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
        ],
      ),
    );
  }

  /// [event] as it happens on [day], with the same time and length.
  MarkdayEvent _occurrenceOn(MarkdayEvent event, DateTime day) {
    final end = event.end;
    // Resolve an ongoing occurrence before building its calendar links.
    final span = end == null
        ? 0
        : DateTime.utc(end.year, end.month, end.day)
            .difference(
                DateTime.utc(event.date.year, event.date.month, event.date.day))
            .inDays;
    final first = DateTime(day.year, day.month, day.day - span);
    final start =
        occurrencesBetween(event, first, day).lastOrNull ?? event.date;
    return MarkdayEvent(
      title: event.title,
      date: start,
      end: end?.copyWith(
          year: start.year, month: start.month, day: start.day + span),
      color: event.color,
      description: event.description,
      url: event.url,
    );
  }
}

class _EventLegend extends StatelessWidget {
  const _EventLegend();

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodySmall;
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final type in SampleEventType.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: type.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(type.label, style: textStyle),
            ],
          ),
      ],
    );
  }
}
