// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:markday/markday.dart';
import 'package:url_launcher/url_launcher.dart';

import 'add_event_dialog.dart';
import 'event_count_label.dart';
import 'event_search_delegate.dart';
import 'ics_download.dart';
import 'reschedule_demo.dart';
import 'sample_events.dart';
import 'server_demo.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  Locale? _locale;

  void _changeLocale(Locale locale) {
    setState(() => _locale = locale);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'markday example',
      locale: _locale,
      // ignore: deprecated_member_use
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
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
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B435E),
          brightness: Brightness.dark,
        ),
      ),
      home: ExamplePage(
        locale: _locale,
        onLocaleChanged: _changeLocale,
      ),
    );
  }
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({
    super.key,
    required this.locale,
    required this.onLocaleChanged,
  });

  final Locale? locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

enum _CalendarView { month, week, hourly }

class _ExamplePageState extends State<ExamplePage>
    with SingleTickerProviderStateMixin {
  final _sampleEvents = sampleEvents(DateTime.now());
  var _addedEvents = <MarkdayEvent>[];
  MarkdayEvent? _lastAdded;
  late final MarkdayController _controller;
  final _continuous = MarkdayController(initialSelectedDay: DateTime.now());
  late final TabController _tabController;

  bool _disableSundays = false;
  bool _showEvents = true;
  _CalendarView _view = _CalendarView.month;
  bool _pickRange = false;

  /// The sample events, or none when they're hidden in the settings drawer.
  List<MarkdayEvent> get _visibleEvents =>
      [if (_showEvents) ..._sampleEvents, ..._addedEvents];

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
          PopupMenuButton<Locale>(
            tooltip: 'Change language',
            icon: const Icon(Icons.language),
            onSelected: widget.onLocaleChanged,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: Locale('en'),
                child: Text('English'),
              ),
              const PopupMenuItem(
                value: Locale('hi'),
                child: Text('हिन्दी'),
              ),
            ],
          ),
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
    final now = DateTime.now();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: MarkdayDayEvents(
            day: day,
            events: events,
            showDeadlineCountdown: true,
            now: now,
            eventBuilder: (context, event) =>
                _buildEventTile(context, event, day: day, now: now),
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
    DateTime? now,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final linkEvent =
        event.recurrence == null ? event : _occurrenceOn(event, day);
    final start = linkEvent.date;
    final end = linkEvent.isDeadline ? null : linkEvent.end;
    final use24HourFormat = MediaQuery.alwaysUse24HourFormatOf(context);
    String formatTime(DateTime time) => localizations.formatTimeOfDay(
          TimeOfDay.fromDateTime(time),
          alwaysUse24HourFormat: use24HourFormat,
        );
    final startTime = formatTime(start);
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
          time = '$startTime – ${formatTime(end)}';
        }
      } else if (isAtMidnight(end)) {
        if (isAtMidnight(start)) {
          time = '${localizations.formatShortMonthDay(start)} – '
              '${localizations.formatShortMonthDay(lastDay)}';
        } else {
          time = '$startTime – ${localizations.formatShortMonthDay(lastDay)}';
        }
      } else {
        time = '$startTime – ${localizations.formatShortMonthDay(end)}, '
            '${formatTime(end)}';
      }
    } else {
      time = startTime;
    }

    const deadlineLabels = MarkdayDeadlineLabels();
    final countdown =
        event.isDeadline ? deadlineCountdown(start, now: now) : null;
    final isClosed = countdown?.isPassed ?? false;
    final accent = ensureVisibleColor(
      event.color ?? colors.primary,
      colors.surface,
    );

    final Widget leading;
    if (event.isDeadline) {
      leading = SizedBox.square(
        dimension: 18,
        child: Center(
          child: Icon(
            isClosed ? Icons.flag_outlined : Icons.flag_rounded,
            size: 18,
            color: isClosed ? colors.onSurfaceVariant : accent,
          ),
        ),
      );
    } else {
      leading = SizedBox.square(
        dimension: 18,
        child: Center(
          child: CircleAvatar(radius: 6, backgroundColor: accent),
        ),
      );
    }

    final subtitleParts = [
      if (event.isDeadline) deadlineLabels.dueLabel(time) else time,
      if (event.description != null) event.description!,
    ];

    Widget? countdownBadge;
    if (countdown != null) {
      final Color bg;
      final Color fg;
      Border? border;
      switch (countdown.status) {
        case MarkdayDeadlineStatus.passed:
          bg = colors.surfaceContainerHighest;
          fg = colors.onSurfaceVariant;
        case MarkdayDeadlineStatus.dueToday:
          bg = colors.errorContainer;
          fg = colors.onErrorContainer;
        case MarkdayDeadlineStatus.upcoming:
          bg = Color.alphaBlend(accent.withAlpha(28), colors.surface);
          fg = ensureVisibleColor(accent, bg, minContrast: 4.5);
          border = Border.all(color: accent.withAlpha(90));
      }
      countdownBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          border: border,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          deadlineLabels.formatCountdown(countdown),
          style: theme.textTheme.labelSmall?.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    final closedTitleColor = ensureVisibleColor(
      colors.onSurface.withAlpha(166),
      colors.surface,
      minContrast: 4.5,
    );
    final closedSubtitleColor = ensureVisibleColor(
      colors.onSurfaceVariant.withAlpha(204),
      colors.surface,
      minContrast: 4.5,
    );

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: linkEvent.url == null
          ? null
          : () => launchUrl(
                linkEvent.url!,
                mode: LaunchMode.externalApplication,
              ),
      leading: leading,
      title: Text(
        event.title,
        style: isClosed
            ? TextStyle(
                color: closedTitleColor,
                decoration: TextDecoration.lineThrough,
                decorationColor: closedTitleColor,
              )
            : (event.isDeadline
                ? const TextStyle(fontWeight: FontWeight.w500)
                : null),
      ),
      subtitle: Text(
        subtitleParts.join(' · '),
        style: isClosed ? TextStyle(color: closedSubtitleColor) : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (countdownBadge != null) countdownBadge,
          if (event.url != null)
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 8, end: 4),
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
    final end = event.isDeadline ? null : event.end;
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
      isDeadline: event.isDeadline,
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
              if (type == SampleEventType.deadline)
                Transform.rotate(
                  angle: 0.7853981633974483,
                  child: Container(
                    width: 8,
                    height: 8,
                    color: type.color,
                  ),
                )
              else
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
