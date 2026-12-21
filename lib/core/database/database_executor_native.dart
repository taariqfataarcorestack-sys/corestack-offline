import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' as native;

QueryExecutor openDatabaseExecutor(
  String path, {
  void Function(CommonDatabase)? setup,
  bool inBackground = true,
}) {
  final file = File(path);
  return inBackground
      ? NativeDatabase.createInBackground(file, setup: setup)
      : NativeDatabase(file, setup: setup);
}

QueryExecutor openDatabaseExecutorFromConnection(
  CommonDatabase database, {
  void Function(CommonDatabase)? setup,
  bool closeUnderlyingOnClose = true,
  bool enableMigrations = true,
}) {
  if (database is! native.Database) {
    throw ArgumentError.value(database, 'database', 'Expected native SQLite');
  }
  return NativeDatabase.opened(
    database,
    setup: setup,
    closeUnderlyingOnClose: closeUnderlyingOnClose,
    enableMigrations: enableMigrations,
  );
}
