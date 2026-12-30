import 'package:drift/drift.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/auth/data/profile_cache_table.dart';
import 'package:nest/features/groups/data/synced_group_tables.dart';
import 'package:nest/features/ledger/data/ledger_tables.dart';
import 'package:nest/features/shopping/data/current_list_table.dart';
import 'package:nest/features/shopping/data/import_tables.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/sync/local_store.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_database.g.dart';

/// 엔진이 만들 테이블. [AppDatabase] 의 테이블과 항상 일치해야 한다.
const List<LocalTableSpec> appTableSpecs = [
  localShoppingItemsSpec,
  shoppingItemsSpec,
  syncedGroupsSpec,
  syncedGroupMembersSpec,
  syncedProfilesSpec,
  cachedProfilesSpec,
  currentListsSpec,
  localShoppingCopiesSpec,
  dismissedImportsSpec,
  ledgerEntriesSpec,
  formerMembersSpec,
  currentLedgersSpec,
];

@DriftDatabase(
  tables: [
    LocalShoppingItems,
    ShoppingItems,
    SyncedGroups,
    SyncedGroupMembers,
    SyncedProfiles,
    CachedProfiles,
    CurrentLists,
    LocalShoppingCopies,
    DismissedImports,
    LedgerEntries,
    FormerMembers,
    CurrentLedgers,
  ],
)
class AppDatabase extends _$AppDatabase {
  new(this._store) : super(_store.executor);

  final LocalStore _store;

  SyncEngine get sync => _store.sync;

  @override
  int get schemaVersion => 1;

  /// 테이블은 엔진이 [appTableSpecs] 로 만든다. drift 가 만들면 안 된다.
  @override
  MigrationStrategy get migration =>
      MigrationStrategy(onCreate: (_) async {}, onUpgrade: (_, _, _) async {});

  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);

  /// 서버 사본(`cache_*`)만 비운다. 사용자 원본(`local_*`)은 건드리지 않는다.
  Future<void> clearServerCache() async {
    for (final table in allTables) {
      if (table.actualTableName.startsWith('cache_')) await delete(table).go();
    }
  }

  Future<void>? _closing;

  /// 여러 번 불러도 한 번만 닫는다. 엔진은 동시에 두 번 닫으면 오류를 낸다.
  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      await super.close();
    } finally {
      await _store.close();
    }
  }
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<AppDatabase> appDatabase(Ref ref) async {
  final path = await ref.watch(databasePathProvider.future);
  final store = await openPowerSyncLocalStore(
    path: path,
    tables: appTableSpecs,
  );
  final database = AppDatabase(store);
  // 여는 사이에 provider 가 정리됐으면 onDispose 가 불리지 않는다.
  if (!ref.mounted) {
    await database.close();
    throw StateError('DB 를 여는 중에 provider 가 정리됨');
  }
  ref.onDispose(database.close);
  return database;
}
