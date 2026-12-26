import 'dart:convert';
import 'dart:io';

Future<String> icsFetchUrl(Uri url) async {
  if (!url.hasScheme ||
      (url.scheme != 'http' && url.scheme != 'https') ||
      url.host.isEmpty) {
    throw const FormatException(
      'Enter a valid http:// or https:// calendar URL.',
    );
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(url);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'text/calendar,*/*');
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'Calendar server returned HTTP ${response.statusCode}.',
      );
    }
    final bytes = await response.fold<List<int>>(<int>[], (all, chunk) {
      all.addAll(chunk);
      if (all.length > 10 * 1024 * 1024) {
        throw const FormatException('The calendar response is too large.');
      }
      return all;
    }).timeout(const Duration(seconds: 20));
    if (bytes.isEmpty) {
      throw const FormatException('The calendar response was empty.');
    }
    final content = utf8.decode(bytes, allowMalformed: false);
    if (!content.contains('BEGIN:VCALENDAR')) {
      throw const FormatException(
        'The downloaded response is not an iCalendar file.',
      );
    }
    return content;
  } on SocketException {
    throw const FormatException(
      'Could not connect to the calendar server.',
    );
  } on HandshakeException {
    throw const FormatException(
      'A secure connection to the calendar server could not be established.',
    );
  } on HttpException {
    throw const FormatException(
      'The calendar server did not return a valid HTTP response.',
    );
  } finally {
    client.close(force: true);
  }
}
