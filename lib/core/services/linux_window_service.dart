/// Stub: Linux window service — no-op on web and Android.
class LinuxWindowService {
  static const hideTitleBarKey = 'linux_hide_title_bar_v1';

  static bool get isSupported => false;

  static Future<void> setTitleBarHidden(bool hidden) async {}
}
