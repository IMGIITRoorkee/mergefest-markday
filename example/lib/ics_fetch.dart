import 'ics_fetch_stub.dart'
    if (dart.library.io) 'ics_fetch_io.dart'
    if (dart.library.html) 'ics_fetch_web.dart';

Future<String> fetchIcsUrl(Uri url) => icsFetchUrl(url);
