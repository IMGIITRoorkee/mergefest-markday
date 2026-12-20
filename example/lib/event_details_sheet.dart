// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

import 'sample_events.dart';

String _typeOf(MarkdayEvent event) {
  for (final type in SampleEventType.values) {
    if (type.color == event.color) return type.label;
  }
  return 'Other';
}

void showEventDetails(
  BuildContext context,
  MarkdayEvent event, {
  DateTime? day,
}) {
  final localizations = MaterialLocalizations.of(context);
  final date = localizations.formatFullDate(day ?? event.date);
  final startTime =
      localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.date));
  final endTime = event.end == null
      ? null
      : localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.end!));
  final time = endTime == null ? startTime : '$startTime – $endTime';
  final description = event.description;

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(event.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text('$date · $time'),
            const SizedBox(height: 8),
            Text('Type: ${_typeOf(event)}'),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(description),
            ],
          ],
        ),
      ),
    ),
  );
}
