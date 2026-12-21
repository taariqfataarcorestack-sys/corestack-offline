import 'package:sqlite3/sqlite3.dart' show Database;

export 'package:sqlite3/common.dart';
export 'package:sqlite3/sqlite3.dart' show Database, sqlite3;

Future<void> initializeBrowserSqlite() async {}

Future<void> flushBrowserSqlite() async {}

Stream<double> backupDatabase(
  Database source,
  Database target, {
  int nPage = 5,
}) => source.backup(target, nPage: nPage);

int databaseHandleAddress(Database database) => database.handle.address;
