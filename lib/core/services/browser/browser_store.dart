import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../utils/app_directories.dart';

/// One versioned snapshot keeps active-tab and tab-list writes consistent.
class BrowserStore {
  BrowserStore({this._directory});
  static const _webStateKey = 'kelivo_browser_state_v1';
  Directory? _directory;
  Future<void> _writes = Future.value();

  Future<Directory> get directory async {
    if (kIsWeb) {
      throw UnsupportedError('Browser state uses browser storage on Web.');
    }
    final root = _directory ??= Directory(
      p.join(
        (await (Platform.isWindows
                ? AppDirectories.getAppDataDirectory()
                : getApplicationSupportDirectory()))
            .path,
        'browser',
      ),
    );
    await root.create(recursive: true);
    return root;
  }

  Future<Map<String, dynamic>> read() async {
    if (kIsWeb) {
      final encoded = (await SharedPreferences.getInstance()).getString(
        _webStateKey,
      );
      return encoded == null ? {} : _decode(encoded);
    }
    final file = File(p.join((await directory).path, 'state.json'));
    if (!await file.exists()) return {};
    return _decode(await file.readAsString());
  }

  Map<String, dynamic> _decode(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic> || decoded['version'] != 1) {
      throw const FormatException('Unsupported browser state');
    }
    return decoded;
  }

  Future<void> write(Map<String, Object?> state) {
    final encoded = jsonEncode({'version': 1, ...state});
    final operation = _writes.then((_) async {
      if (kIsWeb) {
        final saved = await (await SharedPreferences.getInstance()).setString(
          _webStateKey,
          encoded,
        );
        if (!saved) {
          throw StateError(
            'Browser state could not be saved in browser storage.',
          );
        }
        return;
      }
      final target = File(p.join((await directory).path, 'state.json'));
      final temporary = File('${target.path}.tmp');
      await temporary.writeAsString(encoded, flush: true);
      await temporary.rename(target.path);
    });
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }
}
