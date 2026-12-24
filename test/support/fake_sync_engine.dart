import 'dart:async';

import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/sync/local_store.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

import 'test_database.dart';

/// 상태를 시험이 정하는 엔진. 서버와 통신하지 않는다.
final class FakeSyncEngine implements SyncEngine {
  static const synced = SyncState(
    phase: SyncPhase.online,
    hasSynced: true,
    lastSyncedAt: null,
    pendingRecords: 0,
    isUploading: false,
    ownerId: 'a',
    isSuspended: false,
  );

  SyncState _state = synced;
  final StreamController<void> _changes = StreamController.broadcast();
  final List<String> calls = [];

  SyncState get state => _state;
  set state(SyncState value) {
    _state = value;
    _changes.add(null);
  }

  List<SyncRejection> _rejections = const [];
  List<SyncRejection> get rejections => _rejections;
  set rejections(List<SyncRejection> value) {
    _rejections = value;
    _changes.add(null);
  }

  Stream<T> _watch<T>(T Function() read) => Stream<T>.multi((listener) {
    listener.add(read());
    final subscription = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = subscription.cancel;
  }).distinct();

  @override
  Stream<SyncState> watchState() {
    final beforeRead = this.beforeRead;
    if (beforeRead == null) return _watch(() => _state);
    this.beforeRead = null;
    return Stream.fromFuture(beforeRead().then((_) => _state));
  }

  @override
  Stream<List<SyncRejection>> watchRejections() => _watch(() => _rejections);

  @override
  Future<void> connect(SyncBackend backend) async => calls.add('connect');

  @override
  Future<void> disconnect() async => calls.add('disconnect');

  @override
  Future<void> restart() async => calls.add('restart');

  @override
  Future<int> pendingRecords() async => _state.pendingRecords;

  @override
  Future<bool> flush(Duration timeout) async {
    calls.add('flush');
    onFlush?.call();
    return _state.pendingRecords == 0;
  }

  @override
  Future<bool> endSession({
    required UnsentPolicy unsent,
    bool forgetRejections = false,
  }) async {
    onEnd?.call();
    calls.add('end ${unsent.name}${forgetRejections ? ' forget' : ''}');
    if (_state.pendingRecords > 0) {
      if (unsent == UnsentPolicy.abort) return false;
      if (unsent == UnsentPolicy.hide) {
        state = _state.copyWith(isSuspended: true);
        return false;
      }
    }
    state = _state.copyWith(pendingRecords: 0, ownerId: null);
    return true;
  }

  @override
  Future<void> dismissRejections(Set<String> recordIds) async => rejections = [
    for (final rejection in _rejections)
      if (!recordIds.contains(rejection.recordId)) rejection,
  ];

  /// null 이 아니면 전송을 기다리는 사이에 불린다.
  void Function()? onFlush;

  /// null 이 아니면 세션을 끝내기 직전에 불린다.
  void Function()? onEnd;

  /// null 이 아니면 상태를 한 번 읽어 줄 때 먼저 끝나기를 기다린다.
  Future<void> Function()? beforeRead;
}

/// [table] 을 읽은 직후에 한 번 끼어든다.
final class AfterSelect extends QueryInterceptor {
  new(this.table);

  final String table;
  Future<void> Function()? hook;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await executor.runSelect(statement, args);
    final hook = this.hook;
    if (hook != null && statement.contains(table)) {
      this.hook = null;
      await hook();
    }
    return rows;
  }
}

final class _FakeStore implements LocalStore {
  new(this._store, this.sync, this._interceptor);

  final LocalStore _store;
  final QueryInterceptor? _interceptor;
  @override
  final SyncEngine sync;

  @override
  QueryExecutor get executor => switch (_interceptor) {
    final interceptor? => _store.executor.interceptWith(interceptor),
    null => _store.executor,
  };

  @override
  Future<void> close() => _store.close();
}

/// 실제 SQLite 에 [engine] 을 붙인 DB.
Future<AppDatabase> openDatabaseWith(
  FakeSyncEngine engine, {
  QueryInterceptor? interceptor,
}) async => AppDatabase(
  _FakeStore(
    await openPowerSyncLocalStore(
      path: createTemporaryDatabasePath(),
      tables: appTableSpecs,
    ),
    engine,
    interceptor,
  ),
);

/// 서버에서 도착한 그룹을 흉내 낸다. [members] 는 사용자 id 와 이름이다.
Future<void> arriveGroup(
  AppDatabase database,
  String id,
  String name, {
  required Map<String, String> members,
  String? owner,
}) => database.transaction(() async {
  await removeGroup(database, id);
  await database
      .into(database.syncedGroups)
      .insert(SyncedGroupsCompanion.insert(id: id, name: name));
  for (final MapEntry(key: userId, value: name) in members.entries) {
    await database
        .into(database.syncedGroupMembers)
        .insert(
          SyncedGroupMembersCompanion.insert(
            id: '$id-$userId',
            groupId: id,
            userId: userId,
            role: userId == (owner ?? members.keys.first) ? 'owner' : 'member',
          ),
        );
    await (database.delete(
      database.syncedProfiles,
    )..where((t) => t.id.equals(userId))).go();
    await database
        .into(database.syncedProfiles)
        .insert(SyncedProfilesCompanion.insert(id: userId, displayName: name));
  }
});

Future<void> removeGroup(AppDatabase database, String id) =>
    database.transaction(() async {
      await (database.delete(
        database.syncedGroupMembers,
      )..where((t) => t.groupId.equals(id))).go();
      await (database.delete(
        database.syncedGroups,
      )..where((t) => t.id.equals(id))).go();
    });
