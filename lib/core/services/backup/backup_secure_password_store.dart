import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class BackupPasswordStoreUnavailable implements Exception {
  const BackupPasswordStoreUnavailable();
}

class BackupSecurePasswordStore {
  const BackupSecurePasswordStore({this.namespace});

  final String? namespace;

  static const key = 'kelivo.backup.encryption_password';
  static const _store = FlutterSecureStorage();

  String get _key => namespace == null ? key : '$key.$namespace';

  Future<String?> read() async {
    try {
      return await _store.read(key: _key);
    } on PlatformException {
      throw const BackupPasswordStoreUnavailable();
    } on MissingPluginException {
      throw const BackupPasswordStoreUnavailable();
    }
  }

  Future<void> remember(String password) async {
    try {
      await _store.write(key: _key, value: password);
      if (await read() != password) {
        throw const BackupPasswordStoreUnavailable();
      }
    } on PlatformException {
      throw const BackupPasswordStoreUnavailable();
    } on MissingPluginException {
      throw const BackupPasswordStoreUnavailable();
    }
  }

  Future<void> forget() async {
    try {
      await _store.delete(key: _key);
    } on PlatformException {
      throw const BackupPasswordStoreUnavailable();
    } on MissingPluginException {
      throw const BackupPasswordStoreUnavailable();
    }
  }
}
