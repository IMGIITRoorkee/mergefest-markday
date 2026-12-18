// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

/// Searches the events from today to a year ahead, and returns the match the
/// user taps.
class EventSearchDelegate extends SearchDelegate<MarkdayEventMatch?> {
  EventSearchDelegate(this.events, {DateTime? today})
      : today = today ?? DateTime.now(),
        super(searchFieldLabel: 'Search events');

  final List<MarkdayEvent> events;
  final DateTime today;

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.clear),
            tooltip: 'Clear',
            onPressed: () => query = '',
          ),
      ];

  @override
  Widget buildLeading(BuildContext context) => BackButton(
        onPressed: () => close(context, null),
      );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    if (query.trim().isEmpty) {
      return const _Message('Search titles and descriptions');
    }
    final firstDay = DateTime(today.year, today.month, today.day);
    final matches = searchEvents(
      events,
      query,
      firstDay: firstDay,
      lastDay: DateTime(firstDay.year + 1, firstDay.month, firstDay.day),
    );
    if (matches.isEmpty) {
      return _Message('No events in the next year match "${query.trim()}"');
    }
    final localizations = MaterialLocalizations.of(context);
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        final date = match.date;
        final time = date.hour == 0 && date.minute == 0
            ? ''
            : ', ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
        return ListTile(
          leading: Icon(
            Icons.circle,
            size: 12,
            color: match.event.color ?? Theme.of(context).colorScheme.primary,
          ),
          title: Text(match.event.title),
          subtitle: Text(
            '${localizations.formatFullDate(date)}$time'
            '${match.event.recurrence != null ? ' · repeats' : ''}',
          ),
          onTap: () => close(context, match),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );
}
