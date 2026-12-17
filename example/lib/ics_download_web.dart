import 'dart:convert';
import 'dart:js_interop';

@JS('Blob')
extension type _JSBlob._(JSObject _) implements JSObject {
  external factory _JSBlob(JSArray<JSAny> parts, _JSBlobOptions options);
}

extension type _JSBlobOptions._(JSObject _) implements JSObject {
  external factory _JSBlobOptions({String type});
}

@JS('URL.createObjectURL')
external String _createObjectURL(_JSBlob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectURL(String url);

@JS('document.createElement')
external _JSAnchorElement _createElement(String tagName);

extension type _JSAnchorElement._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

void downloadIcsFile(String filename, String content) {
  final bytes = utf8.encode(content);
  final blob = _JSBlob(
    <JSAny>[bytes.toJS].toJS,
    _JSBlobOptions(type: 'text/calendar;charset=utf-8'),
  );
  final url = _createObjectURL(blob);
  final anchor = _createElement('a')
    ..href = url
    ..download = filename;
  anchor.click();
  _revokeObjectURL(url);
}
