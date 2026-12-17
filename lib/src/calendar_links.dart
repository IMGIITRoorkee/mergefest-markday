import 'markday_event.dart';

/// Default length used for calendar links because [MarkdayEvent] has no end time.
const Duration defaultEventDuration = Duration(hours: 1);

/// Builds an "Add to Google Calendar" link for [event].
///
/// Since [MarkdayEvent] has no end time, the event defaults to
/// [defaultEventDuration] (1 hour) unless [duration] is provided.
/// Times are formatted in UTC so Google Calendar opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri googleCalendarLink(
  MarkdayEvent event, {
  Duration duration = defaultEventDuration,
}) {
  final start = event.date.toUtc();
  final end = start.add(duration);
  final description = event.description;

  return _buildHttpsUri('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': event.title,
    'dates': event.isAllDay
        ? '${_formatDate(event.date)}/${_formatDate(_dayAfter(event.date))}'
        : '${_formatGoogleUtc(start)}/${_formatGoogleUtc(end)}',
    if (description != null && description.isNotEmpty) 'details': description,
  });
}

/// Builds an "Add to Outlook" link for [event].
///
/// Since [MarkdayEvent] has no end time, the event defaults to
/// [defaultEventDuration] (1 hour) unless [duration] is provided.
/// Times are formatted in UTC so Outlook opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri outlookCalendarLink(
  MarkdayEvent event, {
  Duration duration = defaultEventDuration,
}) {
  final start = event.date.toUtc();
  final end = start.add(duration);
  final description = event.description;

  return _buildHttpsUri('outlook.live.com', '/calendar/0/deeplink/compose', {
    'path': '/calendar/action/compose',
    'rru': 'addevent',
    'subject': event.title,
    'startdt':
        event.isAllDay ? _formatDate(event.date, '-') : _formatIsoUtc(start),
    'enddt': event.isAllDay
        ? _formatDate(_dayAfter(event.date), '-')
        : _formatIsoUtc(end),
    if (event.isAllDay) 'allday': 'true',
    if (description != null && description.isNotEmpty) 'body': description,
  });
}

/// Builds an HTTPS URI using percent-encoding (`%20` for spaces instead of `+`)
/// so Outlook and Google Calendar preserve spaces across redirects.
Uri _buildHttpsUri(
  String host,
  String path,
  Map<String, String> queryParameters,
) {
  final query = queryParameters.entries
      .map((e) =>
          '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
      .join('&');
  return Uri(scheme: 'https', host: host, path: path, query: query);
}

DateTime _dayAfter(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day + 1);

String _formatDate(DateTime date, [String separator = '']) => [
      _fourDigits(date.year),
      _twoDigits(date.month),
      _twoDigits(date.day),
    ].join(separator);

String _twoDigits(int n) => n.toString().padLeft(2, '0');
String _fourDigits(int n) => n.toString().padLeft(4, '0');

String _formatGoogleUtc(DateTime utc) =>
    '${_fourDigits(utc.year)}${_twoDigits(utc.month)}${_twoDigits(utc.day)}'
    'T${_twoDigits(utc.hour)}${_twoDigits(utc.minute)}${_twoDigits(utc.second)}Z';

String _formatIsoUtc(DateTime utc) =>
    '${_fourDigits(utc.year)}-${_twoDigits(utc.month)}-${_twoDigits(utc.day)}'
    'T${_twoDigits(utc.hour)}:${_twoDigits(utc.minute)}:${_twoDigits(utc.second)}Z';
