import 'dart:convert';
import 'dart:developer' as developer;

import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_tables.dart';
import 'package:powersync/powersync.dart';

/// 엔진의 업로드 큐를 서버로 보낸다. 큐 앞이 막히면 받기까지 멈추므로, 재시도로
/// 풀리지 않는 것만 기록을 남기고 뺀다. 나머지 실패는 큐에 그대로 둔다.
final class UploadQueue implements MutationUploader {
  new(this._backend, List<LocalTableSpec> tables, {required this._onChanged})
    : _functions = {
        for (final table in tables) table.name: ?table.uploadFunction,
      };

  final SyncBackend _backend;
  final Map<String, String> _functions;
  final void Function() _onChanged;

  /// 마지막 전송의 실패. 성공하면 null 로 돌아간다.
  UploadFailure? get lastFailure => _lastFailure;
  UploadFailure? _lastFailure;

  @override
  Future<void> upload(
    PowerSyncDatabase database,
    Future<void> abortSignal,
  ) async {
    final abort = _Abort(abortSignal);
    try {
      // 기본 크기 100 은 maxMutations 와 같다.
      final batch = await database.getCrudBatch();
      if (batch == null) return;
      final rejected = await _send(batch.crud, abort);
      // 연결을 끊은 뒤에는 데이터의 주인이 바뀌었을 수 있다. 다시 보내도 결과가
      // 같으므로 큐에 남겨 둔다.
      if (abort.isRequested) return;
      // 완료보다 먼저 기록해야 중간에 앱이 꺼져도 거부된 사실이 사라지지 않는다.
      await _record(database, rejected);
      await batch.complete();
      _lastFailure = null;
    } on _AbortedException {
      return;
    } on UploadException catch (error) {
      _lastFailure = error.failure;
      rethrow;
    } on Object catch (error) {
      developer.log('업로드 실패: ${error.runtimeType}', name: 'sync');
      _lastFailure = UploadFailure.serverProblem;
      rethrow;
    } finally {
      _onChanged();
    }
  }

  /// 순서를 지키며 같은 함수로 갈 변경끼리 묶어 보낸다.
  Future<List<(CrudEntry, String)>> _send(
    List<CrudEntry> entries,
    _Abort abort,
  ) async {
    final rejected = <(CrudEntry, String)>[];
    var group = <CrudEntry>[];
    String? groupFunction;
    Future<void> flushGroup() async {
      if (groupFunction case final function? when group.isNotEmpty) {
        rejected.addAll(await _sendGroup(function, group, abort));
      }
      group = [];
    }

    for (final entry in entries) {
      final function = _functions[entry.table];
      if (function == null || entry.op == UpdateType.delete) {
        // 읽기 전용 테이블에 쓰거나 하드 삭제한 코드의 버그다. 보낼 방법이 없어
        // 큐에 두면 영원히 막힌다.
        assert(false, '보낼 수 없는 변경: ${entry.op.name} ${entry.table}');
        developer.log(
          '보낼 수 없는 변경: ${entry.op.name} ${entry.table}',
          name: 'sync',
        );
        continue;
      }
      if (function != groupFunction) await flushGroup();
      groupFunction = function;
      group.add(entry);
    }
    await flushGroup();
    return rejected;
  }

  Future<List<(CrudEntry, String)>> _sendGroup(
    String function,
    List<CrudEntry> entries,
    _Abort abort,
  ) async {
    final List<MutationResult> results;
    try {
      results = await abort.guard(
        () => _backend.upload(function, [
          for (final entry in entries) _toMutation(entry),
        ]),
      );
    } on UploadException catch (error) {
      if (error.failure != UploadFailure.badData) rethrow;
      if (entries case [final entry]) return [(entry, 'invalid')];
      return [
        for (final entry in entries)
          ...await _sendGroup(function, [entry], abort),
      ];
    }
    if (results.length != entries.length) {
      throw const UploadException(UploadFailure.serverProblem);
    }
    return [
      for (final (index, result) in results.indexed)
        if (result.status == MutationStatus.rejected)
          (entries[index], result.reason ?? 'invalid'),
    ];
  }

  SyncMutation _toMutation(CrudEntry entry) => SyncMutation(
    id: entry.id,
    kind: _kindOf(entry),
    data: _clean(entry.opData),
    previous: _clean(entry.previousValues),
  );

  Future<void> _record(
    PowerSyncDatabase database,
    List<(CrudEntry, String)> rejected,
  ) async {
    if (rejected.isEmpty) return;
    await database.writeTransaction((tx) async {
      for (final (entry, reason) in rejected) {
        final id = syncRejectionId(_backend.userId, entry.id);
        final earlier = await tx.getOptional(
          'SELECT kind FROM sync_rejections WHERE id = ?',
          [id],
        );
        // 추가가 거부되면 뒤따르는 수정도 거부된다. 사용자에게는 한 건이다.
        if (earlier?['kind'] == MutationKind.put.name) continue;
        final row = await tx.getOptional(
          'SELECT * FROM "${entry.table}" WHERE id = ?',
          [entry.id],
        );
        await tx.execute('DELETE FROM sync_rejections WHERE id = ?', [id]);
        await tx.execute(
          'INSERT INTO sync_rejections '
          '(id, account_id, record_id, table_name, kind, reason, data) '
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
          [
            id,
            _backend.userId,
            entry.id,
            entry.table,
            _kindOf(entry).name,
            reason,
            jsonEncode(row ?? entry.opData ?? const <String, Object?>{}),
          ],
        );
      }
    });
  }
}

/// 연결을 끊으라는 신호. SDK 는 전송이 끝나야 연결을 끊으므로, 응답 없는 서버를
/// 기다리느라 로그아웃이 늦어지지 않게 바로 멈춘다.
final class _Abort {
  new(Future<void> signal) {
    _aborted = signal.then((_) {
      isRequested = true;
      throw const _AbortedException();
    })..ignore();
  }

  late final Future<Never> _aborted;
  bool isRequested = false;

  /// 이미 보낸 요청은 서버에서 처리될 수 있다. 다시 보내도 결과는 같다.
  Future<T> guard<T>(Future<T> Function() send) {
    if (isRequested) throw const _AbortedException();
    return Future.any([send(), _aborted]);
  }
}

final class _AbortedException implements Exception {
  const new();
}

MutationKind _kindOf(CrudEntry entry) =>
    entry.op == UpdateType.put ? MutationKind.put : MutationKind.patch;

/// Postgres 의 JSON 은 U+0000 과 짝이 없는 서로게이트를 받지 못해 요청 전체가
/// 실패한다. 화면에 보이지 않는 문자이므로 지우고 보낸다.
Map<String, Object?> _clean(Map<String, Object?>? values) => {
  for (final MapEntry(:key, :value) in (values ?? const {}).entries)
    key: value is String ? _removeUnstorable(value) : value,
};

String _removeUnstorable(String value) => String.fromCharCodes(
  value.runes.where((rune) => rune != 0 && (rune < 0xD800 || rune > 0xDFFF)),
);
