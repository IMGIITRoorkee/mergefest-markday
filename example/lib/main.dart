import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  final _sampleEvents = sampleEvents(DateTime.now());
  var _addedEvents = <MarkdayEvent>[];
  late final MarkdayController _controller;

  bool _disableSundays = false;
  MarkdayMarkerStyle _markerStyle = MarkdayMarkerStyle.dots;
  bool _showEvents = true;

  /// The sample events, or none when they're hidden in the settings drawer.
  List<MarkdayEvent> get _visibleEvents =>
      [if (_showEvents) ..._sampleEvents, ..._addedEvents];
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
    return _visibleEvents
        .where((e) =>
            eventCoversDay(e, target) ||
            occurrencesBetween(e, target, target).isNotEmpty)
        .toList();
  }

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

    setState(() => _addedEvents = [..._addedEvents, event]);

    final day = DateTime(event.date.year, event.date.month, event.date.day);
    if (!_disableSundays || day.weekday != DateTime.sunday) {
      _controller.selectDay(day);
    }
  }

  void _exportIcs() {
    final ics = eventsToIcs(_visibleEvents);
    downloadIcsFile('placement-events.ics', ics);
  }

  @override
  Widget build(BuildContext context) {
    final selectedDay = _controller.selectedDay;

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
            Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.settings),
                tooltip: 'Settings',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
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
              ],
            ),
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
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const buttonStyle = ButtonStyle(
                          padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                        );
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: _MidpointToolbarRow(
                            minWidth: constraints.maxWidth,
                            minGap: 8,
                            children: [
                              FilledButton.tonal(
                                style: buttonStyle,
                                onPressed: _jumpToNextUpcomingEvent,
                                child: const Text('Next upcoming event'),
                              ),
                              if (selectedDay != null)
                                OutlinedButton(
                                  style: buttonStyle,
                                  onPressed: _controller.clearSelection,
                                  child: const Text('Clear selection'),
                                ),
                              SegmentedButton<MarkdayMarkerStyle>(
                                showSelectedIcon: false,
                                style: const ButtonStyle(
                                  padding: WidgetStatePropertyAll(
                                    EdgeInsets.symmetric(horizontal: 10),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                segments: const [
                                  ButtonSegment(
                                    value: MarkdayMarkerStyle.dots,
                                    label: Text('Dots'),
                                  ),
                                  ButtonSegment(
                                    value: MarkdayMarkerStyle.bar,
                                    label: Text('Bar'),
                                  ),
                                ],
                                selected: {_markerStyle},
                                onSelectionChanged: (selection) => setState(() {
                                  _markerStyle = selection.first;
                                }),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MarkdayCalendar(
                      events: _visibleEvents,
                      controller: _controller,
                      markerStyle: _markerStyle,
                      isDayEnabled: (day) =>
                          !_disableSundays || day.weekday != DateTime.sunday,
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
                  events: _visibleEvents,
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

class _MidpointToolbarRow extends MultiChildRenderObjectWidget {
  const _MidpointToolbarRow({
    required this.minWidth,
    required this.minGap,
    required super.children,
  });

  final double minWidth;
  final double minGap;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderMidpointToolbarRow(minWidth: minWidth, minGap: minGap);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMidpointToolbarRow renderObject,
  ) {
    renderObject
      ..minWidth = minWidth
      ..minGap = minGap;
  }
}

class _ToolbarParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMidpointToolbarRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ToolbarParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ToolbarParentData> {
  _RenderMidpointToolbarRow({
    required double minWidth,
    required double minGap,
  })  : _minWidth = minWidth,
        _minGap = minGap;

  double _minWidth;
  double get minWidth => _minWidth;
  set minWidth(double value) {
    if (_minWidth == value) return;
    _minWidth = value;
    markNeedsLayout();
  }

  double _minGap;
  double get minGap => _minGap;
  set minGap(double value) {
    if (_minGap == value) return;
    _minGap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ToolbarParentData) {
      child.parentData = _ToolbarParentData();
    }
  }

  @override
  void performLayout() {
    final children = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      child.layout(const BoxConstraints(), parentUsesSize: true);
      children.add(child);
      child = childAfter(child);
    }

    if (children.isEmpty) {
      size = constraints.constrain(Size(_minWidth, 0));
      return;
    }

    final maxHeight =
        children.fold<double>(0, (h, c) => math.max(h, c.size.height));
    final left = children.first;
    final right = children.last;

    final double width;
    if (children.length == 3) {
      final mid = children[1];
      final reqLeft = 1.5 * left.size.width +
          0.5 * right.size.width +
          mid.size.width +
          2 * _minGap;
      final reqRight = 0.5 * left.size.width +
          1.5 * right.size.width +
          mid.size.width +
          2 * _minGap;
      width = math.max(_minWidth, math.max(reqLeft, reqRight));

      final leftCenter = left.size.width / 2;
      final rightCenter = width - right.size.width / 2;
      final midCenter = (leftCenter + rightCenter) / 2;
      (mid.parentData as _ToolbarParentData).offset = Offset(
        midCenter - mid.size.width / 2,
        (maxHeight - mid.size.height) / 2,
      );
    } else if (children.length == 2) {
      width = math.max(_minWidth, left.size.width + _minGap + right.size.width);
    } else {
      width = math.max(_minWidth, left.size.width);
    }

    (left.parentData as _ToolbarParentData).offset = Offset(
      0,
      (maxHeight - left.size.height) / 2,
    );
    if (children.length >= 2) {
      (right.parentData as _ToolbarParentData).offset = Offset(
        width - right.size.width,
        (maxHeight - right.size.height) / 2,
      );
    }

    size = constraints.constrain(Size(width, maxHeight));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}
