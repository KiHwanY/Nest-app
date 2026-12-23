import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift_sqlite_async/drift_sqlite_async.dart';
import 'package:logging/logging.dart';
import 'package:nest/sync/local_store.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_sync_engine.dart';
import 'package:nest/sync/sync_tables.dart';
import 'package:powersync/powersync.dart';

/// 로컬 DB 를 연다. 서버 연결은 [LocalStore.sync] 의 `connect` 가 시작한다.
///
/// [retryDelay] 는 연결이나 전송에 실패한 뒤 기다리는 시간이다.
Future<LocalStore> openPowerSyncLocalStore({
  required String path,
  required List<LocalTableSpec> tables,
  Duration retryDelay = const Duration(seconds: 5),
}) async {
  final database = PowerSyncDatabase(
    schema: Schema([
      for (final table in [...tables, ...syncTableSpecs]) _toTable(table),
    ]),
    path: path,
    // SDK 의 기본 로그에는 큐의 내용(장보기 항목)이 섞일 수 있어 내보내지 않는다.
    logger: Logger.detached('sync')..level = Level.OFF,
  );
  try {
    await database.initialize();
  } on Object {
    await database.close();
    rethrow;
  }
  return _PowerSyncLocalStore(
    database,
    PowerSyncSyncEngine(
      database,
      tables,
      options: SyncOptions(retryDelay: retryDelay),
    ),
  );
}

Table _toTable(LocalTableSpec spec) => Table(
  spec.name,
  [
    for (final MapEntry(key: name, value: type) in spec.columns.entries)
      Column(name, switch (type) {
        LocalColumnType.text => ColumnType.text,
        LocalColumnType.integer => ColumnType.integer,
        LocalColumnType.real => ColumnType.real,
      }),
  ],
  localOnly: spec.localOnly,
  trackPreviousValues: spec.trackedPrevious.isEmpty
      ? null
      : TrackPreviousValuesOptions(columnFilter: spec.trackedPrevious),
);

final class _PowerSyncLocalStore implements LocalStore {
  new(this._database, this.sync)
    : executor = SqliteAsyncDriftConnection(_database);

  final PowerSyncDatabase _database;

  @override
  final QueryExecutor executor;

  @override
  final PowerSyncSyncEngine sync;

  @override
  Future<void> close() async {
    await sync.close();
    await executor.close();
    await _database.close();
  }
}
