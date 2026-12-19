import 'date_utils.dart';
import 'markday_event.dart';

/// How long an event lasts in calendar links when it has no [MarkdayEvent.end].
const Duration defaultEventDuration = Duration(hours: 1);

/// Builds an "Add to Google Calendar" link for [event].
///
/// The event lasts for [duration] if it's given, otherwise until
/// [MarkdayEvent.end]. With neither, or with an end that isn't after the
/// start, it lasts [defaultEventDuration] (1 hour).
/// Times are formatted in UTC so Google Calendar opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri googleCalendarLink(
  MarkdayEvent event, {
  Duration? duration,
}) {
  final start = event.date.toUtc();
  final end = _endFor(event, duration);
  final description = event.description;

  return _buildHttpsUri('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': event.title,
    'dates': event.isAllDay
        ? '${_formatDate(event.date)}/${_formatDate(_allDayEnd(event))}'
        : '${_formatGoogleUtc(start)}/${_formatGoogleUtc(end)}',
    if (description != null && description.isNotEmpty) 'details': description,
  });
}

/// Builds an "Add to Outlook" link for [event].
///
/// The event lasts for [duration] if it's given, otherwise until
/// [MarkdayEvent.end]. With neither, or with an end that isn't after the
/// start, it lasts [defaultEventDuration] (1 hour).
/// Times are formatted in UTC so Outlook opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri outlookCalendarLink(
  MarkdayEvent event, {
  Duration? duration,
}) {
  final start = event.date.toUtc();
  final end = _endFor(event, duration);
  final description = event.description;

  return _buildHttpsUri('outlook.live.com', '/calendar/0/deeplink/compose', {
    'path': '/calendar/action/compose',
    'rru': 'addevent',
    'subject': event.title,
    'startdt':
        event.isAllDay ? _formatDate(event.date, '-') : _formatIsoUtc(start),
    'enddt': event.isAllDay
        ? _formatDate(_allDayEnd(event), '-')
        : _formatIsoUtc(end),
    if (event.isAllDay) 'allday': 'true',
    if (description != null && description.isNotEmpty) 'body': description,
  });
}

DateTime _endFor(MarkdayEvent event, Duration? duration) {
  final end = event.end;
  if (duration == null && end != null && end.isAfter(event.date)) {
    return end.toUtc();
  }
  return event.date.toUtc().add(duration ?? defaultEventDuration);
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

DateTime _allDayEnd(MarkdayEvent event) =>
    dayAfterLastCovered(event.date, event.end);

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
