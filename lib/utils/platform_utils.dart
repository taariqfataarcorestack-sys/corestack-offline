import 'dart:io' show exit;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:restart_app/restart_app.dart';

import 'platform_utils_restart_stub.dart'
    if (dart.library.js_interop) 'platform_utils_restart_web.dart'
    as web_restart;

abstract final class PlatformUtils {
  PlatformUtils._();

  static bool get isDesktop => isDesktopTarget;

  static bool get isMobile => isMobileTarget;

  static bool get isDesktopTarget =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  static bool get isMobileTarget =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get isMacOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static bool get isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  static bool get isLinux =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> restartApp() async {
    if (kIsWeb) {
      await web_restart.restartWebApp();
    } else if (defaultTargetPlatform == TargetPlatform.android ||
        isDesktopTarget) {
      final result = await Restart.restartApp(mode: RestartMode.process);
      if (!result.success) {
        throw StateError('restart_app:${result.code ?? 'unknown'}');
      }
    } else {
      exit(0);
    }
  }
}
