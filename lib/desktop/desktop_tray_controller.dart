import '../l10n/app_localizations.dart';

/// Stub: DesktopTrayController — no-op on web and Android.
/// The real implementation used tray_manager + window_manager (desktop only).
class DesktopTrayController {
  DesktopTrayController._();
  static final DesktopTrayController instance = DesktopTrayController._();

  bool get isReady => false;

  Future<void> syncFromSettings(
    AppLocalizations l10n, {
    required bool showTray,
    required bool minimizeToTrayOnClose,
  }) async {}
}
