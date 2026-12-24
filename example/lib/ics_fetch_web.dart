import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

Future<String> icsFetchUrl(Uri url) async {
  final client = http.Client();

  try {
    final request = http.Request('GET', url)
      ..headers['Accept'] = 'text/calendar,*/*';

    final response =
        await client.send(request).timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'Calendar server returned HTTP ${response.statusCode}.',
      );
    }

    final bytes = <int>[];

    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 20),
    )) {
      bytes.addAll(chunk);

      if (bytes.length > 10 * 1024 * 1024) {
        throw const FormatException(
          'The calendar response is too large.',
        );
      }
    }

    if (bytes.isEmpty) {
      throw const FormatException(
        'The calendar response was empty.',
      );
    }

    final content = utf8.decode(bytes, allowMalformed: false);

    if (!content.contains('BEGIN:VCALENDAR')) {
      throw const FormatException(
        'The downloaded response is not an iCalendar file.',
      );
    }

    return content;
  } on http.ClientException {
    throw const FormatException(
      'Could not fetch this URL. The server may block it due to CORS. '
      'Download the .ics file and use Import file instead.',
    );
  } on TimeoutException {
    throw const FormatException(
      'The calendar server took too long to respond.',
    );
  } on FormatException {
    rethrow;
  } finally {
    client.close();
  }
}
