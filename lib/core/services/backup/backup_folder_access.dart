import 'dart:io' show Directory;

enum BackupFolderError implements Exception {
  invalid,
  unavailable,
  permission,
  full,
  bookmark,
}

typedef BackupFolder = ({String path, String bookmark});

class BackupFolderAccess {
  const BackupFolderAccess();
  static const isDesktop = false;

  Future<BackupFolder?> choose() async {
    throw BackupFolderError.unavailable;
  }

  Future<T> access<T>(
    BackupFolder folder, {
    required Future<void> Function(String) refresh,
    required Future<T> Function(Directory) run,
  }) async {
    throw BackupFolderError.unavailable;
  }
}
