import 'package:sqlite3/wasm.dart';

export 'package:sqlite3/common.dart';

typedef Database = CommonDatabase;

WasmSqlite3? _engine;
IndexedDbFileSystem? _fileSystem;

CommonSqlite3 get sqlite3 =>
    _engine ?? (throw StateError('Browser SQLite is not initialized'));

Future<void> initializeBrowserSqlite() async {
  if (_engine != null) return;

  final engine = await WasmSqlite3.loadFromUrl(
    Uri.base.resolve('sqlite3.wasm'),
  );
  final fileSystem = await IndexedDbFileSystem.open(
    dbName: 'kelivo_sqlite',
    writeAutomatically: true,
  );
  engine.registerVirtualFileSystem(fileSystem, makeDefault: true);
  _fileSystem = fileSystem;
  _engine = engine;
}

Future<void> flushBrowserSqlite() async {
  await _fileSystem?.flush();
}

IndexedDbFileSystem get browserSqliteFileSystem =>
    _fileSystem ?? (throw StateError('Browser SQLite is not initialized'));

Stream<double> backupDatabase(
  Database source,
  Database target, {
  int nPage = 5,
}) => throw UnsupportedError(
  'Database backup files are not available in a browser',
);

int databaseHandleAddress(Database database) => throw UnsupportedError(
  'Native SQLite handles are not available in a browser',
);
