import 'dart:js_interop';

@JS('window.location.reload')
external void _reloadPage();

Future<void> restartWebApp() async {
  _reloadPage();
}
