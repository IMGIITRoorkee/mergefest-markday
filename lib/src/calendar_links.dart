import 'date_utils.dart';
import 'markday_event.dart';

/// How long an event lasts in calendar links when it has no [MarkdayEvent.end].
const Duration defaultEventDuration = Duration(hours: 1);

/// Builds an "Add to Google Calendar" link for [event].
///
/// The event lasts for [duration] if it's given, otherwise until
/// [MarkdayEvent.end]. With neither, or with an end that isn't after the
/// start, it lasts [defaultEventDuration] (1 hour). Deadlines
/// ([MarkdayEvent.isDeadline]) ignore [MarkdayEvent.end] and default to a
/// zero-duration marker at [MarkdayEvent.date] unless [duration] is passed.
/// Times are formatted in UTC so Google Calendar opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri googleCalendarLink(
  MarkdayEvent event, {
  Duration? duration,
}) {
  final details = _eventDetails(event);
  final String dates;
  if (event.isAllDay) {
    final endExclusive =
        dayFromNumber(lastCoveredDayNumber(event.date, event.end) + 1);
    dates =
        '${_formatGoogleDate(event.date)}/${_formatGoogleDate(endExclusive)}';
  } else {
    final start = event.date.toUtc();
    final end = _endFor(event, duration);
    dates = '${_formatGoogleUtc(start)}/${_formatGoogleUtc(end)}';
  }

  return _buildHttpsUri('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': event.title,
    'dates': dates,
    if (details != null) 'details': details,
  });
}

/// Builds an "Add to Outlook" link for [event].
///
/// The event lasts for [duration] if it's given, otherwise until
/// [MarkdayEvent.end]. With neither, or with an end that isn't after the
/// start, it lasts [defaultEventDuration] (1 hour). Deadlines
/// ([MarkdayEvent.isDeadline]) ignore [MarkdayEvent.end] and default to a
/// zero-duration marker at [MarkdayEvent.date] unless [duration] is passed.
/// Times are formatted in UTC so Outlook opens the event at the right
/// instant regardless of the device's time zone.
/// For a recurring event, uses [MarkdayEvent.date] (the first occurrence).
Uri outlookCalendarLink(
  MarkdayEvent event, {
  Duration? duration,
}) {
  final details = _eventDetails(event);
  if (event.isAllDay) {
    final endExclusive =
        dayFromNumber(lastCoveredDayNumber(event.date, event.end) + 1);
    return _buildHttpsUri('outlook.live.com', '/calendar/0/deeplink/compose', {
      'path': '/calendar/action/compose',
      'rru': 'addevent',
      'allday': 'true',
      'subject': event.title,
      'startdt': _formatIsoDate(event.date),
      'enddt': _formatIsoDate(endExclusive),
      if (details != null) 'body': details,
    });
  }
  final start = event.date.toUtc();
  final end = _endFor(event, duration);

  return _buildHttpsUri('outlook.live.com', '/calendar/0/deeplink/compose', {
    'path': '/calendar/action/compose',
    'rru': 'addevent',
    'subject': event.title,
    'startdt': _formatIsoUtc(start),
    'enddt': _formatIsoUtc(end),
    if (details != null) 'body': details,
  });
}

String? _eventDetails(MarkdayEvent event) {
  final description = event.description;
  final url = event.url;
  if (url == null) {
    return description == null || description.isEmpty ? null : description;
  }
  if (description == null || description.isEmpty) return url.toString();
  return '$description\n${url.toString()}';
}

/// Links for subscribing a calendar app to a live `.ics` feed.
class CalendarFeedLinks {
  const CalendarFeedLinks({
    required this.webcal,
    required this.google,
    required this.outlook,
  });

  /// A `webcal://` link, which phones and Apple Calendar open as a subscription.
  final Uri webcal;

  /// A Google Calendar "add by URL" subscription link.
  final Uri google;

  /// An Outlook "add from web" subscription link.
  final Uri outlook;
}

/// Builds subscription links for a live `.ics` feed at [feedUrl].
///
/// Pass [name] to pre-fill the calendar title in Outlook's subscribe dialog.
CalendarFeedLinks calendarFeedLinks(
  Uri feedUrl, {
  String? name,
}) {
  final webcal = feedUrl.replace(scheme: 'webcal');
  final httpFeed =
      feedUrl.scheme == 'webcal' ? feedUrl.replace(scheme: 'https') : feedUrl;

  return CalendarFeedLinks(
    webcal: webcal,
    google: _buildHttpsUri('calendar.google.com', '/calendar/r', {
      'cid': webcal.toString(),
    }),
    outlook: _buildHttpsUri('outlook.live.com', '/calendar/0/addfromweb', {
      'url': httpFeed.toString(),
      if (name != null && name.isNotEmpty) 'name': name,
    }),
  );
}

DateTime _endFor(MarkdayEvent event, Duration? duration) {
  if (duration != null) return event.date.toUtc().add(duration);
  if (event.isDeadline) return event.date.toUtc();
  final end = event.end;
  if (end != null && end.isAfter(event.date)) {
    return end.toUtc();
  }
  return event.date.toUtc().add(defaultEventDuration);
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

String _twoDigits(int n) => n.toString().padLeft(2, '0');
String _fourDigits(int n) => n.toString().padLeft(4, '0');

String _formatGoogleDate(DateTime d) =>
    '${_fourDigits(d.year)}${_twoDigits(d.month)}${_twoDigits(d.day)}';

String _formatIsoDate(DateTime d) =>
    '${_fourDigits(d.year)}-${_twoDigits(d.month)}-${_twoDigits(d.day)}';

String _formatGoogleUtc(DateTime utc) =>
    '${_fourDigits(utc.year)}${_twoDigits(utc.month)}${_twoDigits(utc.day)}'
    'T${_twoDigits(utc.hour)}${_twoDigits(utc.minute)}${_twoDigits(utc.second)}Z';

String _formatIsoUtc(DateTime utc) =>
    '${_fourDigits(utc.year)}-${_twoDigits(utc.month)}-${_twoDigits(utc.day)}'
    'T${_twoDigits(utc.hour)}:${_twoDigits(utc.minute)}:${_twoDigits(utc.second)}Z';
