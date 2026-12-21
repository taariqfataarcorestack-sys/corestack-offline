import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'mermaid_cache.dart';

@JS()
@staticInterop
class _Mermaid {}

extension _MermaidInterop on _Mermaid {
  external void initialize(JSObject options);
  external JSPromise<JSAny?> run(JSObject options);
}

@JS('window.mermaid')
external _Mermaid? get _globalMermaid;

@JS('Object')
external JSFunction get _objectConstructor;

JSObject _jsObject([Map<String, Object?> values = const {}]) {
  final object = _objectConstructor.callAsConstructor<JSObject>();
  for (final entry in values.entries) {
    object[entry.key] = _toJs(entry.value);
  }
  return object;
}

JSAny? _toJs(Object? value) {
  return switch (value) {
    null => null,
    String string => string.toJS,
    bool boolean => boolean.toJS,
    num number => number.toJS,
    List<Object?> values => values.map(_toJs).toList().toJS,
    Map<String, Object?> values => _jsObject(values),
    _ => throw ArgumentError.value(value, 'value', 'Cannot convert to JS'),
  };
}

class MermaidViewHandle {
  final Widget widget;
  final Future<bool> Function() exportPng;
  final Future<Uint8List?> Function()? exportPngBytes;

  MermaidViewHandle({
    required this.widget,
    required this.exportPng,
    this.exportPngBytes,
  });
}

final Map<String, web.HTMLDivElement> _containers = {};

/// Web-only Mermaid renderer using JS injection (no extra Dart packages).
/// Returns a handle with the widget and an export-to-PNG action.
MermaidViewHandle? createMermaidView(
  String code,
  bool dark, {
  Map<String, String>? themeVars,
  GlobalKey? viewKey,
  bool isSvg = false,
}) {
  if (isSvg) return null;
  final container = web.document.createElement('div') as web.HTMLDivElement
    ..style.width = '100%'
    ..style.height = '${MermaidHeightCache.get(code)?.ceil() ?? 120}px'
    ..style.display = 'block';

  final mermaidDiv = web.document.createElement('div') as web.HTMLDivElement
    ..classList.add('mermaid')
    ..style.width = '100%'
    ..style.display = 'block'
    ..textContent = code;

  final style = web.document.createElement('style') as web.HTMLStyleElement
    ..textContent = '.mermaid{ text-align:center; margin: 12px 0; }';

  container
    ..appendChild(style)
    ..appendChild(mermaidDiv);

  final viewType =
      'mermaid-view-${DateTime.now().microsecondsSinceEpoch}-${_viewSeq++}';
  container.id = viewType;
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int id) {
    return container;
  });
  _containers[viewType] = container;

  _ensureMermaidLoaded().then((_) async {
    try {
      final mermaid = _globalMermaid;
      if (mermaid == null) return;
      final init = <String, Object?>{
        'startOnLoad': false,
        'theme': dark ? 'dark' : 'default',
        'securityLevel': 'loose',
        'fontFamily': 'inherit',
      };
      if (themeVars != null && themeVars.isNotEmpty) {
        init['themeVariables'] = themeVars;
      }
      mermaid.initialize(_jsObject(init));
      final options = _jsObject()..['nodes'] = <JSAny?>[mermaidDiv].toJS;
      await mermaid.run(options).toDart;

      final svg = mermaidDiv.querySelector('svg');
      if (svg != null) {
        final height = svg.getBoundingClientRect().height.ceil();
        container.style.height = '${height + 16}px';
        MermaidHeightCache.put(code, (height + 16).toDouble());
      }
    } catch (_) {
      // The source remains visible when Mermaid cannot render.
    }
  });

  Future<bool> export() async {
    try {
      final current = _containers[viewType];
      if (current == null) return false;
      final svg = current.querySelector('.mermaid svg');
      if (svg == null) return false;
      final rect = svg.getBoundingClientRect();
      final scale = web.window.devicePixelRatio * 2;
      final canvas =
          web.document.createElement('canvas') as web.HTMLCanvasElement
            ..width = (rect.width * scale).floor()
            ..height = (rect.height * scale).floor();
      final context = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
      if (context == null) return false;

      final clone = svg.cloneNode(true) as web.SVGSVGElement;
      final xml = web.XMLSerializer().serializeToString(clone);
      final image = web.document.createElement('img') as web.HTMLImageElement;
      final loaded = Completer<void>();
      void complete(web.Event event) {
        if (!loaded.isCompleted) loaded.complete();
      }

      image
        ..addEventListener('load', complete.toJS)
        ..addEventListener('error', complete.toJS)
        ..src = 'data:image/svg+xml;charset=utf-8,${Uri.encodeComponent(xml)}';
      await loaded.future;

      final background = themeVars?['background'] ?? '#ffffff';
      context
        ..fillStyle = background.toJS
        ..fillRect(0, 0, canvas.width.toDouble(), canvas.height.toDouble())
        ..drawImage(
          image,
          0,
          0,
          canvas.width.toDouble(),
          canvas.height.toDouble(),
        );
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement
        ..href = canvas.toDataURL('image/png')
        ..download = 'mermaid_${DateTime.now().millisecondsSinceEpoch}.png'
        ..style.display = 'none';
      web.document.body?.appendChild(anchor);
      anchor.click();
      anchor.remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List?> exportBytes() async => null;

  return MermaidViewHandle(
    widget: HtmlElementView(viewType: viewType),
    exportPng: export,
    exportPngBytes: exportBytes,
  );
}

int _viewSeq = 0;
Completer<void>? _loader;

Future<void> _ensureMermaidLoaded() {
  if (web.window.hasProperty('mermaid'.toJS).toDart) return Future.value();
  if (_loader != null) return _loader!.future;
  _loader = Completer<void>();

  final script = web.document.createElement('script') as web.HTMLScriptElement
    ..src = 'assets/mermaid.min.js'
    ..defer = true
    ..async = true
    ..type = 'text/javascript';
  void complete(web.Event event) {
    if (!(_loader?.isCompleted ?? true)) _loader!.complete();
  }

  script
    ..addEventListener('load', complete.toJS)
    ..addEventListener('error', complete.toJS);
  web.document.head?.appendChild(script);
  return _loader!.future;
}
