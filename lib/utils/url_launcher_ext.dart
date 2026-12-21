import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

extension BuildContextUrlLauncher on BuildContext {
  Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
