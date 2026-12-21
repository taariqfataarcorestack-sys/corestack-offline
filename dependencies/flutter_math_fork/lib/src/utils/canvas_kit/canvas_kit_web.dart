import 'dart:js_interop';

/// Whether the CanvasKit renderer is being used on web.
///
/// Always returns `false` on non-web.
///
/// See https://stackoverflow.com/a/66777112/6509751 for reference.
@JS('flutterCanvasKit')
external JSAny? get _flutterCanvasKit;

bool get isCanvasKit => _flutterCanvasKit != null;
