import 'dart:math';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

import 'event_count_label.dart';
import 'sample_events.dart';

/// Pretends to be a server: it answers after a short, random delay, so
/// answers can arrive out of order, and fails while [failing] is on.
class FakeEventServer {
  final _random = Random();
  bool failing = false;
  int requests = 0;

  Future<List<MarkdayEvent>> getEvents(DateTime firstDay, DateTime lastDay) {
    requests++;
    final delay = Duration(milliseconds: 600 + _random.nextInt(800));
    final fail = failing;
    return Future.delayed(delay, () {
      if (fail) throw Exception('The server is down');
      return [
        for (var day = firstDay;
            !day.isAfter(lastDay);
            day = DateTime(day.year, day.month, day.day + 1))
          ..._eventsOn(day),
      ];
    });
  }

  /// The same made-up events every time a day is asked for.
  List<MarkdayEvent> _eventsOn(DateTime day) {
    final seed = day.year * 400 + day.month * 32 + day.day;
    return switch (seed % 9) {
      0 => [
          MarkdayEvent(
            title: 'Pre-placement talk',
            date: DateTime(day.year, day.month, day.day, 17),
            color: SampleEventType.interview.color,
          ),
        ],
      4 => [
          MarkdayEvent(
            title: 'Online assessment',
            date: DateTime(day.year, day.month, day.day, 18),
            color: SampleEventType.assessment.color,
          ),
          MarkdayEvent(
            title: 'Resume deadline',
            date: DateTime(day.year, day.month, day.day, 23, 59),
            color: SampleEventType.deadline.color,
          ),
        ],
      _ => const [],
    };
  }
}

/// A calendar that loads each month from [FakeEventServer].
class ServerDemoPage extends StatefulWidget {
  const ServerDemoPage({super.key});

  @override
  State<ServerDemoPage> createState() => _ServerDemoPageState();
}

class _ServerDemoPageState extends State<ServerDemoPage> {
  final _server = FakeEventServer();
  final _controller = MarkdayController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        MarkdayCalendar(
          eventCountLabel: eventCountLabelOf(context),
          controller: _controller,
          eventLoader: _server.getEvents,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Make the server fail'),
          value: _server.failing,
          onChanged: (value) => setState(() => _server.failing = value),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: _controller.reloadEvents,
            icon: const Icon(Icons.refresh),
            label: const Text('Reload events'),
          ),
        ),
        const Divider(height: 32),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final events = [..._controller.loadedEvents]
              ..sort((a, b) => a.date.compareTo(b.date));
            final String status;
            if (_controller.isLoadingEvents) {
              status = 'Loading…';
            } else if (_controller.eventsError != null) {
              status = 'Failed to load';
            } else {
              status = '${events.length} events loaded';
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${localizations.formatMonthYear(_controller.month)}: '
                  '$status · requests so far: ${_server.requests}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final event in events)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 6,
                      backgroundColor: event.color,
                    ),
                    title: Text(event.title),
                    subtitle: Text(
                      localizations.formatMediumDate(event.date.toLocal()),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
