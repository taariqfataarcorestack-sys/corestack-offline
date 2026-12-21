import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Stub: DesktopWindowController — no-op on web and Android.
/// The real implementation used window_manager + bitsdojo_window (desktop only).
class DesktopWindowController {
  DesktopWindowController._();

  @visibleForTesting
  DesktopWindowController.forTesting(void Function(AsyncCallback) _);

  static final DesktopWindowController instance = DesktopWindowController._();

  static bool supportsWindowPin(TargetPlatform platform) => false;

  final alwaysOnTop = ValueNotifier(false);

  Future<void> toggleAlwaysOnTop() async {}

  Future<void> initializeAndShow({
    String? title,
    bool linuxHideTitleBar = false,
    bool show = true,
  }) async {}
}
