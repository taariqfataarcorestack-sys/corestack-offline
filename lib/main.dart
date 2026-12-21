import 'main_native.dart' if (dart.library.js_interop) 'main_web.dart' as app;

Future<void> main(List<String> arguments) => app.main(arguments);
