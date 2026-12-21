Future<String> icsFetchUrl(Uri url) async {
  throw const FormatException(
    'Direct URL imports are blocked by browser CORS. '
    'Download the .ics file and use Import file instead.',
  );
}
