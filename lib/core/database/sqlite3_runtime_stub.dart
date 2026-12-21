import 'package:sqlite3/common.dart';

export 'package:sqlite3/common.dart';

typedef Database = CommonDatabase;

CommonSqlite3 get sqlite3 => throw UnsupportedError('SQLite is unavailable');

Future<void> initializeBrowserSqlite() async {
  throw UnsupportedError('Browser SQLite is unavailable');
}

Future<void> flushBrowserSqlite() async {}

Stream<double> backupDatabase(
  Database source,
  Database target, {
  int nPage = 5,
}) => throw UnsupportedError('SQLite backup is unavailable');

int databaseHandleAddress(Database database) =>
    throw UnsupportedError('SQLite handles are unavailable');
