import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/backend_authenticator.dart';
import 'package:nest/sync/powersync/upload_queue.dart';
import 'package:nest/sync/reread_stream.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:nest/sync/sync_tables.dart';
import 'package:powersync/powersync.dart';

typedef _Owner = ({String accountId, bool isSuspended});

final class PowerSyncSyncEngine implements SyncEngine {
  new(this._database, this._tables, {this._options});

  final PowerSyncDatabase _database;
  final List<LocalTableSpec> _tables;
  final SyncOptions? _options;

  /// 엔진이 알려 주지 않는 변화(큐 비움, 연결 시작과 끊음)를 알린다.
  final _changes = StreamController<void>.broadcast();
  SyncBackend? _backend;
  UploadQueue? _queue;
  Future<void> _last = Future.value();

  /// 연결과 비우기가 겹치면 이전 계정의 데이터가 섞일 수 있어 하나씩 실행한다.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> connect(SyncBackend backend) => _exclusive(() async {
    if (_backend?.userId == backend.userId) return;
    try {
      await _connect(backend);
    } on Object {
      // 연결된 것으로 남겨 두면 다시 시도해도 위에서 끝난다.
      await _disconnect();
      rethrow;
    }
  });

  Future<void> _connect(SyncBackend backend) async {
    final owner = await _readOwner();
    if (owner?.accountId != backend.userId) await _clear();
    await _writeOwner(backend.userId, isSuspended: false);
    final queue = UploadQueue(backend, _tables, onChanged: _notify);
    _backend = backend;
    _queue = queue;
    await _open(backend, queue);
    _notify();
  }

  Future<void> _open(SyncBackend backend, UploadQueue queue) =>
      _database.connect(
        connector: ConnectRequest(
          endpoint: backend.endpoint.toString(),
          authenticator: BackendAuthenticator(backend),
          uploader: queue,
        ),
        options: _options,
      );

  @override
  Future<void> restart() => _exclusive(() async {
    final (backend, queue) = (_backend, _queue);
    if (backend == null || queue == null) return;
    try {
      await _database.disconnect();
      await _open(backend, queue);
      _notify();
    } on Object {
      await _disconnect();
      rethrow;
    }
  });

  @override
  Future<void> disconnect() => _exclusive(_disconnect);

  @override
  Future<bool> endSession({required bool discardPending}) =>
      _exclusive(() async {
        await _disconnect();
        final owner = await _readOwner();
        if (owner != null && !discardPending && await pendingRecords() > 0) {
          await _writeOwner(owner.accountId, isSuspended: true);
          _notify();
          return false;
        }
        await _clear();
        _notify();
        return true;
      });

  Future<void> _disconnect() async {
    _backend = null;
    _queue = null;
    await _database.disconnect();
    _notify();
  }

  /// 주인 기록을 마지막에 지운다. 중간에 꺼지면 다음 연결에서 다시 비운다. 비우는
  /// 동안 데이터가 서버에서 사라진 것으로 보이지 않게 먼저 숨긴다.
  Future<void> _clear() async {
    if (await _readOwner() case final owner?) {
      await _writeOwner(owner.accountId, isSuspended: true);
    }
    // clearLocal 이 true 이면 이 휴대폰의 장보기 목록까지 지워진다.
    await _database.disconnectAndClear(clearLocal: false);
    await _database.execute('DELETE FROM sync_owner');
  }

  @override
  Future<int> pendingRecords() async {
    final row = await _database.get(
      "SELECT count(DISTINCT data ->> 'type' || ' ' || (data ->> 'id')) AS n "
      'FROM ps_crud',
    );
    return row['n'] as int;
  }

  @override
  Future<bool> flush(Duration timeout) async {
    try {
      await watchState()
          .firstWhere((state) => state.pendingRecords == 0)
          .timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<_Owner?> _readOwner() async {
    final row = await _database.getOptional(
      'SELECT account_id, is_suspended FROM sync_owner',
    );
    if (row == null) return null;
    return (
      accountId: row['account_id'] as String,
      isSuspended: row['is_suspended'] == 1,
    );
  }

  Future<void> _writeOwner(String accountId, {required bool isSuspended}) =>
      _database.writeTransaction((tx) async {
        await tx.execute('DELETE FROM sync_owner');
        await tx.execute(
          'INSERT INTO sync_owner (id, account_id, is_suspended) '
          "VALUES ('owner', ?, ?)",
          [accountId, if (isSuspended) 1 else 0],
        );
      });

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Stream<SyncState> watchState() => _watch(_readState, (a, b) => a == b, {
    for (final table in _tables)
      if (!table.localOnly) table.name,
    syncOwnerSpec.name,
  });

  @override
  Stream<List<SyncRejection>> watchRejections() => _watch(
    _readRejections,
    listEquals,
    {syncRejectionsSpec.name, syncOwnerSpec.name},
  );

  Stream<T> _watch<T extends Object>(
    Future<T> Function() read,
    bool Function(T, T) isSame,
    Set<String> tables,
  ) => rereadOn(
    [_database.onChange(tables), _database.statusStream, _changes.stream],
    read,
    isSame: isSame,
    isClosed: () => _database.closed,
  );

  Future<SyncState> _readState() async {
    final owner = await _readOwner();
    final pending = await pendingRecords();
    final status = _database.currentStatus;
    return SyncState(
      phase: _phaseOf(status),
      hasSynced: owner != null && (status.hasSynced ?? false),
      lastSyncedAt: owner == null ? null : status.lastSyncedAt,
      pendingRecords: pending,
      isUploading: status.uploading,
      ownerId: owner?.accountId,
      isSuspended: owner?.isSuspended ?? false,
    );
  }

  SyncPhase _phaseOf(SyncStatus status) {
    if (_backend == null) return SyncPhase.off;
    switch (_queue?.lastFailure) {
      case UploadFailure.accountGone ||
          UploadFailure.badData ||
          UploadFailure.serverProblem:
        return SyncPhase.failed;
      case UploadFailure.retry || UploadFailure.unauthorized:
        return SyncPhase.offline;
      case null:
        break;
    }
    if (status.connected) return SyncPhase.online;
    return switch (status.downloadError) {
      null => SyncPhase.connecting,
      SyncResponseException() ||
      PowerSyncProtocolException() => SyncPhase.failed,
      _ => SyncPhase.offline,
    };
  }

  Future<List<SyncRejection>> _readRejections() async {
    final rows = await _database.getAll(
      'SELECT * FROM sync_rejections '
      'WHERE account_id = (SELECT account_id FROM sync_owner) ORDER BY id',
    );
    return [
      for (final row in rows)
        SyncRejection(
          table: row['table_name'] as String,
          recordId: row['record_id'] as String,
          kind: MutationKind.values.byName(row['kind'] as String),
          reason: row['reason'] as String,
          data: jsonDecode(row['data'] as String) as Map<String, Object?>,
        ),
    ];
  }

  Future<void> close() async {
    await _exclusive(_disconnect);
    await _changes.close();
  }
}
