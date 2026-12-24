import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/backend_authenticator.dart';
import 'package:nest/sync/powersync/owner_record.dart';
import 'package:nest/sync/powersync/rejection_log.dart';
import 'package:nest/sync/powersync/upload_queue.dart';
import 'package:nest/sync/reread_stream.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:nest/sync/sync_tables.dart';
import 'package:powersync/powersync.dart';

final class PowerSyncSyncEngine implements SyncEngine {
  new(this._database, this._tables, {this._options});

  final PowerSyncDatabase _database;
  final List<LocalTableSpec> _tables;
  final SyncOptions? _options;
  late final _owner = OwnerRecord(_database);
  late final _rejections = RejectionLog(_database);

  /// 엔진이 알려 주지 않는 변화(큐 비움, 연결 시작과 끊음)를 알린다.
  final _changes = StreamController<void>.broadcast();
  SyncBackend? _backend;
  UploadQueue? _queue;
  bool _hasFailedToOpen = false;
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
    final owner = await _owner.read();
    if (owner?.accountId != backend.userId) await _clear();
    await _owner.write(backend.userId);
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
      _hasFailedToOpen = false;
    } on Object {
      // 연결 대상은 남겨 두어 다시 시도할 수 있게 한다.
      _hasFailedToOpen = true;
      rethrow;
    } finally {
      _notify();
    }
  });

  @override
  Future<void> disconnect() => _exclusive(_disconnect);

  @override
  Future<bool> endSession({
    required UnsentPolicy unsent,
    bool forgetRejections = false,
  }) => _exclusive(() async {
    // 먼저 숨겨야 그 뒤의 쓰기가 거부되어, 센 뒤에 쓴 변경이 묻지도 않고
    // 버려지는 일이 없다.
    if (!await _owner.hide(unlessPending: unsent == UnsentPolicy.abort)) {
      return false;
    }
    await _disconnect();
    if (unsent == UnsentPolicy.hide && await pendingRecords() > 0) {
      return false;
    }
    if (forgetRejections) await _rejections.forgetAll();
    await _clear();
    _notify();
    return true;
  });

  Future<void> _disconnect() async {
    _backend = null;
    _queue = null;
    _hasFailedToOpen = false;
    await _database.disconnect();
    _notify();
  }

  /// 주인 기록을 마지막에 지운다. 중간에 꺼지면 다음 연결에서 다시 비운다. 비우는
  /// 동안 데이터가 서버에서 사라진 것으로 보이지 않게 먼저 숨긴다.
  Future<void> _clear() async {
    await _owner.hide();
    // clearLocal 이 true 이면 이 휴대폰의 장보기 목록까지 지워진다.
    await _database.disconnectAndClear(clearLocal: false);
    await _owner.delete();
  }

  @override
  Future<int> pendingRecords() => _owner.countPending();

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
    _rejections.read,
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
    final owner = await _owner.read();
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
    if (_hasFailedToOpen) return SyncPhase.failed;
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

  @override
  Future<void> dismissRejections(Set<String> recordIds) =>
      _rejections.dismiss(recordIds);

  Future<void> close() async {
    await _exclusive(_disconnect);
    await _changes.close();
  }
}
