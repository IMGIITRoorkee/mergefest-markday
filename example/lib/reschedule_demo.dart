// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:markday/markday.dart';

import 'event_count_label.dart';

class RescheduleDemo extends StatefulWidget {
  const RescheduleDemo({super.key});

  @override
  State<RescheduleDemo> createState() => _RescheduleDemoState();
}

class _RescheduleDemoState extends State<RescheduleDemo> {
  static final original = DateTime(2026, 12, 28, 9);
  static final replacement = DateTime(2027, 1, 2, 14);
  final controller = MarkdayController(initialSelectedDay: original);
  var moved = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final interview = MarkdayEvent(
      title: 'Mock interview',
      date: DateTime(2026, 12, 21, 9),
      recurrence: MarkdayRecurrence(
        frequency: MarkdayFrequency.weekly,
        count: 3,
        rescheduled: {if (moved) original: replacement},
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Reschedule one interview')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Mock interviews repeat on Mondays at 9 AM.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    setState(() => moved = !moved);
                    controller.selectDay(moved ? replacement : original);
                  },
                  child: Text(moved
                      ? 'Restore Dec 28, 9 AM'
                      : 'Move Dec 28 to Jan 2, 2 PM'),
                ),
                MarkdayCalendar(
                  events: [interview],
                  controller: controller,
                  eventCountLabel: eventCountLabelOf(context),
                ),
                const Divider(),
                SizedBox(
                  height: 240,
                  child:
                      MarkdayAgenda(events: [interview], startDate: original),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
