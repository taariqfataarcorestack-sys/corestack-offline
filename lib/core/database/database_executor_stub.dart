import 'package:drift/drift.dart';
import 'package:sqlite3/common.dart';

QueryExecutor openDatabaseExecutor(
  String path, {
  void Function(CommonDatabase)? setup,
  bool inBackground = true,
}) {
  throw UnsupportedError('No database executor for this platform');
}

QueryExecutor openDatabaseExecutorFromConnection(
  CommonDatabase database, {
  void Function(CommonDatabase)? setup,
  bool closeUnderlyingOnClose = true,
  bool enableMigrations = true,
}) {
  throw UnsupportedError('No database executor for this platform');
}
