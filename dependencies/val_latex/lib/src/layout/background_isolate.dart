import 'dart:async';
import 'dart:isolate';

import '../font/math_font.dart';
import '../options.dart';
import '../parser/parser.dart';
import 'engine.dart';
import 'options.dart';
import 'transfer.dart';

SendPort? _worker;
Future<SendPort>? _starting;
RawReceivePort? _replies;
Isolate? _isolate;
var _next = 0;
final Map<int, Completer<MathLayout>> _pending = {};

Completer<SendPort>? _ready;

Future<SendPort> _start() async {
  final ready = _ready = Completer<SendPort>();
  // Stopping may fail it before it is awaited below; that is not an
  // unhandled error (the await still sees it).
  ready.future.ignore();
  final replies = RawReceivePort();
  _replies = replies;
  replies.handler = (Object? message) {
    if (message is SendPort) {
      ready.complete(message);
      _keepAlive();
      return;
    }
    final [id as int, data, error] = message! as List<Object?>;
    final completer = _pending.remove(id);
    _keepAlive();
    if (completer == null) return;
    if (error != null) {
      completer.completeError(error);
    } else {
      completer.complete(
        decodeLayout(data! as List<Object?>, [MathFont.latinModern]),
      );
    }
  };
  final isolate = await Isolate.spawn(_serve, replies.sendPort);
  // Stopped while it spawned: it is not this worker any more.
  if (!identical(_ready, ready)) isolate.kill();
  _isolate ??= identical(_ready, ready) ? isolate : null;
  return _worker = await ready.future;
}

/// The reply port keeps the program running only while a layout is on
/// its way, so a program that used the worker can still exit.
void _keepAlive() => _replies?.keepIsolateAlive = _pending.isNotEmpty;

void _serve(SendPort main) {
  final requests = ReceivePort();
  main.send(requests.sendPort);
  requests.listen((message) {
    final [id, source, parse, layout] = message as List<Object?>;
    try {
      final result = layoutFormula(
        LatexParser(source! as String, options: parse! as ParseOptions).parse(),
        options: layout! as LayoutOptions,
        font: MathFont.latinModern,
      );
      main.send([id, encodeLayout(result), null]);
    } on Object catch (e) {
      // The error itself, so a LatexParseException stays one; a few
      // objects cannot cross isolates, and those arrive as text.
      try {
        main.send([id, null, e]);
      } on Object {
        main.send([id, null, StateError('$e')]);
      }
    }
  });
}

/// Sends the job to the worker isolate, starting it on first use.
Future<MathLayout> layoutInBackground(
  String source,
  ParseOptions parseOptions,
  LayoutOptions layoutOptions,
) async {
  final worker = _worker ?? await (_starting ??= _start());
  final id = _next++;
  final completer = _pending[id] = Completer<MathLayout>();
  _keepAlive();
  worker.send([id, source, parseOptions, layoutOptions]);
  return completer.future;
}

/// Stops the worker; pending requests fail.
void stopBackgroundLayout() {
  // A worker still starting will never answer: fail what waits for it.
  final ready = _ready;
  if (ready != null && !ready.isCompleted) {
    ready.completeError(StateError('background layout stopped'));
  }
  _ready = null;
  _isolate?.kill();
  _replies?.close();
  _isolate = null;
  _replies = null;
  _worker = null;
  _starting = null;
  for (final c in _pending.values) {
    c.completeError(StateError('background layout stopped'));
  }
  _pending.clear();
}
