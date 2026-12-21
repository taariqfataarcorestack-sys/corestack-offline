import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../models/backup_encryption_algorithm.dart';
import 'backup_cancel_token.dart';
import 'backup_task_progress.dart';

typedef BackupPasswordPrompt = Future<String?> Function({required bool retry});

final class BackupDecryptionException implements Exception {
  const BackupDecryptionException();

  @override
  String toString() => 'backup_decryption_failed';
}

abstract final class BackupEncryption {
  static const extension = 'kbackup';

  @visibleForTesting
  static bool debugDisableSodium = false;

  static Future<String> passwordVerifier(String password, {String? existing}) =>
      Future.error(
        UnsupportedError(
          'Encrypted backup password verification is native-only',
        ),
      );

  static Future<bool> isEncrypted(File file) => Future.error(
    UnsupportedError('File-backed backups are unavailable in the browser'),
  );

  static Future<void> encryptFile({
    required File source,
    required File destination,
    required String password,
    BackupEncryptionAlgorithm algorithm = BackupEncryptionAlgorithm.aes256Gcm,
    BackupProgressSink? onProgress,
    BackupCancelToken? cancelToken,
  }) => Future.error(
    UnsupportedError('File-backed backups are unavailable in the browser'),
  );

  static Future<void> decryptFile({
    required File source,
    required File destination,
    required String password,
    BackupProgressSink? onProgress,
    BackupCancelToken? cancelToken,
  }) => Future.error(
    UnsupportedError('File-backed backups are unavailable in the browser'),
  );
}
