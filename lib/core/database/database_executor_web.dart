import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

import 'sqlite3_runtime_web.dart';

QueryExecutor openDatabaseExecutor(
  String path, {
  void Function(CommonDatabase)? setup,
  bool inBackground = false,
}) {
  return WasmDatabase(
    sqlite3: sqlite3,
    path: path,
    fileSystem: browserSqliteFileSystem,
    setup: setup,
  );
}

QueryExecutor openDatabaseExecutorFromConnection(
  CommonDatabase database, {
  void Function(CommonDatabase)? setup,
  bool closeUnderlyingOnClose = true,
  bool enableMigrations = true,
}) => WasmDatabase.opened(
  database,
  setup: setup,
  closeUnderlyingOnClose: closeUnderlyingOnClose,
  enableMigrations: enableMigrations,
);
