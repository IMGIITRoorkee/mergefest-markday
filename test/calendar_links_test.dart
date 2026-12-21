import 'package:flutter_test/flutter_test.dart';
import 'package:markday/markday.dart';

void main() {
  group('googleCalendarLink', () {
    test('builds a UTC link with the default 1-hour duration', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12, 30),
        description: '90 minutes, 3 coding questions',
      );

      final uri = googleCalendarLink(event);

      expect(uri.scheme, 'https');
      expect(uri.host, 'calendar.google.com');
      expect(uri.path, '/calendar/render');
      expect(uri.queryParameters, {
        'action': 'TEMPLATE',
        'text': 'Online assessment',
        'dates': '20261218T123000Z/20261218T133000Z',
        'details': '90 minutes, 3 coding questions',
      });
    });

    test('converts local DateTime to UTC and supports custom duration', () {
      final localDate = DateTime(2026, 12, 18, 18, 0);
      final expectedStart = localDate.toUtc();
      final expectedEnd = localDate.add(const Duration(minutes: 90)).toUtc();
      String fmt(DateTime d) => '${d.year.toString().padLeft(4, '0')}'
          '${d.month.toString().padLeft(2, '0')}'
          '${d.day.toString().padLeft(2, '0')}'
          'T${d.hour.toString().padLeft(2, '0')}'
          '${d.minute.toString().padLeft(2, '0')}'
          '${d.second.toString().padLeft(2, '0')}Z';

      final event = MarkdayEvent(title: 'OA', date: localDate);
      final uri = googleCalendarLink(
        event,
        duration: const Duration(minutes: 90),
      );

      expect(uri.queryParameters['dates'],
          '${fmt(expectedStart)}/${fmt(expectedEnd)}');
      expect(uri.queryParameters.containsKey('details'), isFalse);
    });

    test('encodes special characters in title and description', () {
      final event = MarkdayEvent(
        title: 'R&D Test #1: C++ & Python = 100%?',
        date: DateTime.utc(2026, 12, 18, 10),
        description: 'Room L-1 / Hall A\nBring ID + pen & "laptop"',
      );

      final uri = googleCalendarLink(event);

      expect(uri.queryParameters['text'], event.title);
      expect(uri.queryParameters['details'], event.description);
      expect(uri.query, contains('%26'));
      expect(uri.query, contains('%3D'));
      expect(uri.query, contains('%23'));
      expect(uri.query, contains('%2B'));
      expect(uri.query, contains('%25'));
      expect(uri.query, contains('%3F'));
    });

    test('omits details when description is empty', () {
      final event = MarkdayEvent(
        title: 'Pre-placement talk',
        date: DateTime.utc(2026, 12, 18, 16),
        description: '',
      );

      final uri = googleCalendarLink(event);

      expect(uri.queryParameters.containsKey('details'), isFalse);
    });
  });

    test('includes the event URL in details', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12),
        description: 'Complete the assessment',
        url: Uri.parse('https://example.com/assessment'),
      );

      expect(
        googleCalendarLink(event).queryParameters['details'],
        'Complete the assessment\nhttps://example.com/assessment',
      );
    });

    test('includes URL in details when description is absent', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 18, 12),
        url: Uri.parse('https://example.com/assessment'),
      );

      expect(
        googleCalendarLink(event).queryParameters['details'],
        'https://example.com/assessment',
      );
    });

  group('outlookCalendarLink', () {
    test('builds a UTC deeplink with the default 1-hour duration', () {
      final event = MarkdayEvent(
        title: 'Globex interviews',
        date: DateTime.utc(2026, 12, 20, 9, 15),
        description: 'Shortlist out the evening before',
      );

      final uri = outlookCalendarLink(event);

      expect(uri.scheme, 'https');
      expect(uri.host, 'outlook.live.com');
      expect(uri.path, '/calendar/0/deeplink/compose');
      expect(uri.queryParameters, {
        'path': '/calendar/action/compose',
        'rru': 'addevent',
        'subject': 'Globex interviews',
        'startdt': '2026-12-20T09:15:00Z',
        'enddt': '2026-12-20T10:15:00Z',
        'body': 'Shortlist out the evening before',
      });
    });

    test('converts local DateTime to UTC and omits null description', () {
      final localDate = DateTime(2026, 12, 20, 14, 0);
      final expectedStart = localDate.toUtc();
      final expectedEnd = localDate.add(const Duration(hours: 2)).toUtc();
      String fmt(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}T'
          '${d.hour.toString().padLeft(2, '0')}:'
          '${d.minute.toString().padLeft(2, '0')}:'
          '${d.second.toString().padLeft(2, '0')}Z';

      final event = MarkdayEvent(title: 'Interview', date: localDate);
      final uri =
          outlookCalendarLink(event, duration: const Duration(hours: 2));

      expect(uri.queryParameters['startdt'], fmt(expectedStart));
      expect(uri.queryParameters['enddt'], fmt(expectedEnd));
      expect(uri.queryParameters.containsKey('body'), isFalse);
    });

    test('encodes special characters in subject and body', () {
      final event = MarkdayEvent(
        title: 'QA & DevOps: 100% + Bonus?',
        date: DateTime.utc(2026, 12, 20, 10),
        description: 'Link: https://example.com/a?x=1&y=2#top',
      );

      final uri = outlookCalendarLink(event);

      expect(uri.queryParameters['subject'], event.title);
      expect(uri.queryParameters['body'], event.description);
      expect(uri.query, contains('%20'));
      expect(uri.query, isNot(contains('+')));
      expect(uri.query, contains('%26'));
      expect(uri.query, contains('%3D'));
      expect(uri.query, contains('%2B'));
      expect(uri.query, contains('%25'));
      expect(uri.query, contains('%3F'));
      expect(uri.query, contains('%23'));
    });

    test('omits body when description is empty', () {
      final event = MarkdayEvent(
        title: 'Pre-placement talk',
        date: DateTime.utc(2026, 12, 20, 16),
        description: '',
      );

      final uri = outlookCalendarLink(event);

      expect(uri.queryParameters.containsKey('body'), isFalse);
    });
  });

  group('outlookCalendarLink URL', () {
    test('includes the event URL in body', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 20, 9),
        description: 'Complete the assessment',
        url: Uri.parse('https://example.com/assessment'),
      );

      expect(
        outlookCalendarLink(event).queryParameters['body'],
        'Complete the assessment\nhttps://example.com/assessment',
      );
    });

    test('includes URL in body when description is absent', () {
      final event = MarkdayEvent(
        title: 'Online assessment',
        date: DateTime.utc(2026, 12, 20, 9),
        url: Uri.parse('https://example.com/assessment'),
      );

      expect(
        outlookCalendarLink(event).queryParameters['body'],
        'https://example.com/assessment',
      );
    });
  });

  group('an event with an end', () {
    final drive = MarkdayEvent(
      title: 'Hiring drive',
      date: DateTime.utc(2026, 12, 21, 9),
      end: DateTime.utc(2026, 12, 23, 17),
    );

    test('ends at its end in both links', () {
      expect(googleCalendarLink(drive).queryParameters['dates'],
          '20261221T090000Z/20261223T170000Z');
      expect(outlookCalendarLink(drive).queryParameters['enddt'],
          '2026-12-23T17:00:00Z');
    });

    test('ends after the duration when one is given', () {
      const duration = Duration(minutes: 90);
      expect(
          googleCalendarLink(drive, duration: duration)
              .queryParameters['dates'],
          '20261221T090000Z/20261221T103000Z');
      expect(
          outlookCalendarLink(drive, duration: duration)
              .queryParameters['enddt'],
          '2026-12-21T10:30:00Z');
    });

    test('lasts an hour when the end is not after the start', () {
      final start = DateTime.utc(2026, 12, 21, 9);
      for (final end in [start, DateTime.utc(2026, 12, 20)]) {
        final event = MarkdayEvent(title: 'Talk', date: start, end: end);
        expect(googleCalendarLink(event).queryParameters['dates'],
            '20261221T090000Z/20261221T100000Z');
        expect(outlookCalendarLink(event).queryParameters['enddt'],
            '2026-12-21T10:00:00Z');
      }
    });
  });

  group('calendarFeedLinks', () {
    test('builds webcal, Google Calendar, and Outlook subscription links', () {
      final feed = Uri.parse('https://example.com/placements/feed.ics');
      final links = calendarFeedLinks(feed, name: 'Placements');

      expect(
          links.webcal.toString(), 'webcal://example.com/placements/feed.ics');

      expect(links.google.scheme, 'https');
      expect(links.google.host, 'calendar.google.com');
      expect(links.google.path, '/calendar/r');
      expect(links.google.queryParameters, {
        'cid': 'webcal://example.com/placements/feed.ics',
      });

      expect(links.outlook.scheme, 'https');
      expect(links.outlook.host, 'outlook.live.com');
      expect(links.outlook.path, '/calendar/0/addfromweb');
      expect(links.outlook.queryParameters, {
        'url': 'https://example.com/placements/feed.ics',
        'name': 'Placements',
      });
    });

    test('encodes addresses with spaces and query strings', () {
      final feed = Uri.parse(
        'https://example.com/my feed.ics?dept=cse&year=2026',
      );
      final links = calendarFeedLinks(feed, name: 'Placement Feed');

      expect(
        links.webcal.toString(),
        'webcal://example.com/my%20feed.ics?dept=cse&year=2026',
      );
      expect(
        links.google.queryParameters['cid'],
        'webcal://example.com/my%20feed.ics?dept=cse&year=2026',
      );
      expect(
        links.outlook.queryParameters['url'],
        'https://example.com/my%20feed.ics?dept=cse&year=2026',
      );
      expect(links.outlook.queryParameters['name'], 'Placement Feed');
      expect(links.outlook.query, isNot(contains('+')));
    });

    test('normalizes webcal input to https for Outlook and omits empty name',
        () {
      final feed = Uri.parse('webcal://example.com/feed.ics');
      final links = calendarFeedLinks(feed, name: '');

      expect(links.webcal.toString(), 'webcal://example.com/feed.ics');
      expect(
        links.outlook.queryParameters,
        {'url': 'https://example.com/feed.ics'},
      );
    });
  });
}
