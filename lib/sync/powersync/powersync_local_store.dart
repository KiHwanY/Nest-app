import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift_sqlite_async/drift_sqlite_async.dart';
import 'package:nest/sync/local_store.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:powersync/powersync.dart';

/// 서버에 연결하지 않고 로컬 DB 만 연다.
Future<LocalStore> openPowerSyncLocalStore({
  required String path,
  required List<LocalTableSpec> tables,
}) async {
  final database = PowerSyncDatabase(
    schema: Schema([for (final table in tables) _toTable(table)]),
    path: path,
  );
  try {
    await database.initialize();
  } on Object {
    await database.close();
    rethrow;
  }
  return _PowerSyncLocalStore(database);
}

Table _toTable(LocalTableSpec spec) => Table(spec.name, [
  for (final MapEntry(key: name, value: type) in spec.columns.entries)
    Column(name, switch (type) {
      LocalColumnType.text => ColumnType.text,
      LocalColumnType.integer => ColumnType.integer,
      LocalColumnType.real => ColumnType.real,
    }),
], localOnly: spec.localOnly);

final class _PowerSyncLocalStore implements LocalStore {
  new(this._database) : executor = SqliteAsyncDriftConnection(_database);

  final PowerSyncDatabase _database;

  @override
  final QueryExecutor executor;

  @override
  Future<void> close() async {
    await executor.close();
    await _database.close();
  }
}
