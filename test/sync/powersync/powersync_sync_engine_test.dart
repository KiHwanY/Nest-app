import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/sync/local_store.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

const _notes = LocalTableSpec(
  name: 'notes',
  columns: {'body': LocalColumnType.text, 'done_at': LocalColumnType.text},
  localOnly: false,
  uploadFunction: 'save_notes',
  trackedPrevious: ['done_at'],
);
const _memos = LocalTableSpec(
  name: 'memos',
  columns: {'body': LocalColumnType.text},
  localOnly: false,
  uploadFunction: 'save_memos',
);
const _private = LocalTableSpec(
  name: 'local_notes',
  columns: {'body': LocalColumnType.text},
  localOnly: true,
);

void main() {
  late Directory directory;
  late HttpServer service;
  late int serviceStatus;
  late LocalStore store;
  late _TestDatabase database;

  Future<void> open() async {
    store = await openPowerSyncLocalStore(
      path: '${directory.path}/nest.db',
      tables: const [_notes, _memos, _private],
      retryDelay: const Duration(milliseconds: 50),
    );
    database = _TestDatabase(store.executor);
  }

  Future<void> close() async {
    await database.close();
    await store.close();
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('nest_sync');
    // 연결만 유지하는 동기화 서비스. 엔진은 연결돼 있을 때만 전송을 다시
    // 시도한다. 받기는 test_backend 에서 실제 서비스로 확인한다.
    serviceStatus = 200;
    service = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..listen((request) async {
        final response = request.response..statusCode = serviceStatus;
        if (serviceStatus == 200 && request.uri.path == '/sync/stream') {
          response
            ..bufferOutput = false
            ..headers.set('Content-Type', 'application/x-ndjson')
            ..write('{"token_expires_in": 3600}\n');
          return;
        }
        if (serviceStatus == 200) {
          response.write('{"data": {"write_checkpoint": "1"}}');
        }
        await response.close();
      });
    await open();
  });
  tearDown(() async {
    await close();
    await service.close(force: true);
    directory.deleteSync(recursive: true);
  });

  _FakeBackend backend([String userId = 'a']) =>
      _FakeBackend(userId, Uri.parse('http://127.0.0.1:${service.port}'));
  Future<void> run(String sql) => database.customStatement(sql);
  Future<List<Map<String, Object?>>> rows(String table) async => [
    for (final row in await database.customSelect('SELECT * FROM $table').get())
      row.data,
  ];
  Future<SyncState> until(bool Function(SyncState state) accept) => store.sync
      .watchState()
      .firstWhere(accept)
      .timeout(const Duration(seconds: 5));
  Future<void> addNote(String id, [String body = '우유']) =>
      run("INSERT INTO notes (id, body) VALUES ('$id', '$body')");

  test('연결하지 않으면 큐에 쌓이고, 연결하면 순서대로 보낸 뒤 비운다', () async {
    await addNote('1');
    await run("UPDATE notes SET body = '두유' WHERE id = '1'");
    await addNote('2');
    final waiting = await until((state) => state.pendingRecords == 2);
    expect(waiting.phase, SyncPhase.off);
    expect(waiting.hasSynced, isFalse);

    // 주인 없는 데이터는 누구 것인지 몰라 비운다. 먼저 주인을 정한다.
    final server = backend();
    await store.sync.connect(server);
    expect(await rows('notes'), isEmpty);
    await addNote('1');
    await run("UPDATE notes SET body = '두유' WHERE id = '1'");

    await until((state) => state.pendingRecords == 0);
    expect(server.sent.map((m) => (m.id, m.kind)), [
      ('1', MutationKind.put),
      ('1', MutationKind.patch),
    ]);
    expect(server.sent.last.data, {'body': '두유'});
    expect(server.sent.last.previous, {'done_at': null});
  });

  test('테이블마다 자기 함수로, 섞여 있어도 순서대로 보낸다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    await addNote('1');
    await run("INSERT INTO memos (id, body) VALUES ('2', 'x')");
    await addNote('3');
    server.isOffline = false;
    await until((state) => state.pendingRecords == 0);

    expect(server.functions, ['save_notes', 'save_memos', 'save_notes']);
  });

  test('일시적 실패와 서버 문제는 큐에 두고, 풀리면 이어서 보낸다', () async {
    const phases = {
      UploadFailure.retry: SyncPhase.offline,
      UploadFailure.unauthorized: SyncPhase.offline,
      UploadFailure.serverProblem: SyncPhase.failed,
      UploadFailure.accountGone: SyncPhase.failed,
    };
    final server = backend();
    await store.sync.connect(server);
    for (final MapEntry(key: failure, value: phase) in phases.entries) {
      server.failure = failure;
      await addNote(failure.name);
      final state = await until(
        (state) => state.phase == phase && state.pendingRecords == 1,
      );
      expect(state.isSuspended, isFalse);
      server.failure = null;
      await until((state) => state.pendingRecords == 0);
    }
    expect(await store.sync.watchRejections().first, isEmpty);
  });

  test('거부된 항목은 기록하고 뒤의 변경은 계속 보낸다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    server.rejects = {'2': 'not_allowed'};
    await addNote('1');
    await addNote('2', '달걀');
    await run("UPDATE notes SET done_at = 'x' WHERE id = '2'");
    await addNote('3');
    server.isOffline = false;
    await until((state) => state.pendingRecords == 0);

    // 추가와 그 뒤의 수정이 모두 거부돼도 사용자에게는 한 건이다.
    final [rejection] = await store.sync.watchRejections().first;
    expect(rejection.recordId, '2');
    expect(rejection.kind, MutationKind.put);
    expect(rejection.reason, 'not_allowed');
    expect(rejection.table, 'notes');
    expect(rejection.data, {'id': '2', 'body': '달걀', 'done_at': 'x'});
    expect(server.sent.last.id, '3');
  });

  test('값 때문에 요청 전체가 실패하면 나눠 보내 그것만 거부한다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    server.poison = '2';
    for (final id in ['1', '2', '3']) {
      await addNote(id);
    }
    server.isOffline = false;
    await until((state) => state.pendingRecords == 0);

    final rejections = await store.sync.watchRejections().first;
    expect(rejections.map((r) => (r.recordId, r.reason)), [('2', 'invalid')]);
    expect(server.accepted, ['1', '3']);
  });

  test('서버가 저장할 수 없는 문자는 지우고 보낸다', () async {
    final server = backend();
    await store.sync.connect(server);
    await database.customInsert(
      "INSERT INTO notes (id, body) VALUES ('1', ?)",
      variables: [const Variable<String>('우\u0000유🥛')],
    );
    await until((state) => state.pendingRecords == 0);
    expect(server.sent.single.data['body'], '우유🥛');
  });

  test('다른 계정으로 연결하면 이전 계정의 데이터와 큐를 비운다', () async {
    await run("INSERT INTO local_notes (id, body) VALUES ('1', '내 것')");
    await store.sync.connect(backend()..isOffline = true);
    await addNote('1');
    await until((state) => state.pendingRecords == 1);
    // 비우기 전에 앱이 꺼졌다가 다시 켜진 상황이다.
    await close();
    await open();
    expect((await until((_) => true)).ownerId, 'a');

    final next = backend('b');
    await store.sync.connect(next);
    expect(await rows('notes'), isEmpty);
    await addNote('2');
    final state = await until((state) => state.pendingRecords == 0);
    expect(state.ownerId, 'b');
    expect(next.sent.map((mutation) => mutation.id), ['2']);
    expect(await rows('local_notes'), hasLength(1));
  });

  test('다시 켜서 같은 계정으로 연결하면 남은 변경을 이어서 보낸다', () async {
    await store.sync.connect(backend()..isOffline = true);
    await addNote('1');
    await close();
    await open();
    final server = backend();
    await store.sync.connect(server);
    await until((state) => state.pendingRecords == 0);
    expect(server.sent.single.id, '1');
  });

  test('세션을 끝낼 때 보낼 것이 없으면 비운다', () async {
    await run("INSERT INTO local_notes (id, body) VALUES ('1', '내 것')");
    await store.sync.connect(backend());
    await addNote('1');
    await until((state) => state.pendingRecords == 0);

    expect(await store.sync.endSession(unsent: UnsentPolicy.hide), isTrue);
    final state = await until((_) => true);
    expect((state.phase, state.ownerId), (SyncPhase.off, null));
    expect(await rows('notes'), isEmpty);
    expect(await rows('local_notes'), hasLength(1));
  });

  test('보낼 것이 있으면 숨긴 채 보관하고, 버리기를 고르면 비운다', () async {
    await store.sync.connect(backend()..isOffline = true);
    await addNote('1');
    expect(await store.sync.endSession(unsent: UnsentPolicy.hide), isFalse);
    final kept = await until((_) => true);
    expect((kept.isSuspended, kept.pendingRecords), (true, 1));

    // 같은 계정이 돌아오면 이어서 보낸다.
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    expect((await until((_) => true)).isSuspended, isFalse);

    expect(await store.sync.endSession(unsent: UnsentPolicy.discard), isTrue);
    expect((await until((_) => true)).pendingRecords, 0);
    expect(await rows('notes'), isEmpty);
    expect(server.sent, isEmpty);
  });

  test('abort 는 보낼 것이 있으면 연결도 데이터도 그대로 둔다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    await addNote('1');
    expect(await store.sync.endSession(unsent: UnsentPolicy.abort), isFalse);
    final state = await until((_) => true);
    expect((state.isSuspended, state.pendingRecords), (false, 1));
    expect(state.phase, isNot(SyncPhase.off));

    server.isOffline = false;
    await until((state) => state.pendingRecords == 0);
    expect(await store.sync.endSession(unsent: UnsentPolicy.abort), isTrue);
    expect((await until((_) => true)).ownerId, isNull);
  });

  test('다시 시도하면 끊었다가 이어서 보낸다', () async {
    await store.sync.restart();
    expect((await until((_) => true)).phase, SyncPhase.off);

    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    await addNote('1');
    server.isOffline = false;
    await store.sync.restart();
    await until((state) => state.pendingRecords == 0);
    expect(server.sent.single.id, '1');
    await until((state) => state.phase == SyncPhase.online);
  });

  test('다시 시도하다 실패하면 문제로 알리고, 또 시도할 수 있다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    await addNote('1');
    server.isEndpointBroken = true;
    await expectLater(store.sync.restart(), throwsStateError);
    expect((await until((_) => true)).phase, SyncPhase.failed);

    server
      ..isEndpointBroken = false
      ..isOffline = false;
    await store.sync.restart();
    await until((state) => state.pendingRecords == 0);
    expect(server.sent.single.id, '1');
  });

  test('flush 는 다 보내면 true, 시간 안에 못 보내면 false', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    await addNote('1');
    expect(await store.sync.flush(const Duration(milliseconds: 200)), isFalse);
    server.isOffline = false;
    expect(await store.sync.flush(const Duration(seconds: 5)), isTrue);
  });

  test('동기화 서비스가 거부하면 failed, 닿지 못하면 offline', () async {
    serviceStatus = 400;
    await store.sync.connect(backend());
    await until((state) => state.phase == SyncPhase.failed);
    await service.close(force: true);
    await until((state) => state.phase == SyncPhase.offline);
  });

  test('응답을 기다리는 중에 계정이 바뀌어도 기다리지 않고, 섞이지 않는다', () async {
    final first = backend()
      ..hold = Completer()
      ..rejects = {'1': 'not_allowed'};
    await store.sync.connect(first);
    await addNote('1');
    await first.isHeld.future.timeout(const Duration(seconds: 5));

    final next = backend('b');
    await store.sync.connect(next).timeout(const Duration(seconds: 3));
    await addNote('2');
    first.hold!.complete();
    final state = await until((state) => state.pendingRecords == 0);

    expect(state.ownerId, 'b');
    expect(next.sent.map((mutation) => mutation.id), ['2']);
    expect((await rows('notes')).map((row) => row['id']), ['2']);
    expect(await rows('sync_rejections'), isEmpty);
  });

  test('나눠 보내는 중에도 끊으면 남은 것을 보내지 않는다', () async {
    final server = backend()..isOffline = true;
    await store.sync.connect(server);
    for (final id in ['1', '2', '3']) {
      await addNote(id);
    }
    // 묶음은 값 오류로 실패하고, 첫 단건에서 응답이 멈춘다.
    server
      ..poison = '3'
      ..hold = Completer()
      ..isOffline = false;
    await server.isHeld.future.timeout(const Duration(seconds: 5));
    await store.sync.disconnect().timeout(const Duration(seconds: 3));
    server.hold!.complete();
    await pumpEventQueue();

    expect(server.sent.map((mutation) => mutation.id), ['1']);
    expect(await store.sync.pendingRecords(), 3);
  });

  test('거부를 기록하지 못하면 큐에서 빼지 않는다', () async {
    await run(
      'CREATE TRIGGER broken BEFORE INSERT ON ps_data_local__sync_rejections '
      "BEGIN SELECT RAISE(ABORT, 'x'); END",
    );
    await store.sync.connect(backend()..rejects = {'1': 'not_allowed'});
    await addNote('1');
    final state = await until((state) => state.phase == SyncPhase.failed);
    expect(state.pendingRecords, 1);

    await run('DROP TRIGGER broken');
    await until((state) => state.pendingRecords == 0);
    expect(await store.sync.watchRejections().first, hasLength(1));
  });

  test('같은 항목이 두 계정에서 거부되면 각자의 기록이 남는다', () async {
    for (final (user, body) in [('a', '우유'), ('b', '달걀')]) {
      await store.sync.connect(backend(user)..rejects = {'1': 'not_allowed'});
      await addNote('1', body);
      await until((state) => state.pendingRecords == 0);
      final [rejection] = await store.sync.watchRejections().first;
      expect((rejection.recordId, rejection.data['body']), ('1', body));
    }
    expect(await rows('sync_rejections'), hasLength(2));
  });

  test('확인한 거부는 내 것만 지워지고, 계정이 사라지면 남은 것도 지운다', () async {
    Future<void> reject(String account, String record) => run(
      'INSERT INTO sync_rejections '
      '(id, account_id, record_id, table_name, kind, reason, data) VALUES '
      "('$account/$record', '$account', '$record', 'notes', 'put', 'x', '{}')",
    );
    await store.sync.connect(backend());
    await reject('a', '1');
    await reject('a', '2');
    await reject('b', '1');

    await run('UPDATE sync_owner SET is_suspended = 1');
    expect(await store.sync.watchRejections().first, isEmpty);
    await run('UPDATE sync_owner SET is_suspended = 0');

    await store.sync.dismissRejections({'1'});
    expect(
      (await rows('sync_rejections')).map((row) => row['id']),
      unorderedEquals(['a/2', 'b/1']),
    );

    await store.sync.endSession(
      unsent: UnsentPolicy.discard,
      forgetRejections: true,
    );
    expect((await rows('sync_rejections')).map((row) => row['id']), ['b/1']);
  });

  test('연결에 실패한 뒤 같은 계정으로 다시 연결할 수 있다', () async {
    final server = backend()..isEndpointBroken = true;
    await expectLater(store.sync.connect(server), throwsStateError);
    expect((await until((_) => true)).phase, SyncPhase.off);

    server.isEndpointBroken = false;
    await store.sync.connect(server);
    await addNote('1');
    await until((state) => state.pendingRecords == 0);
    expect(server.sent, hasLength(1));
  });

  test('토큰이 거부되면 다음에는 새 토큰을 요청한다', () async {
    serviceStatus = 401;
    final server = backend();
    await store.sync.connect(server);
    final watch = Stopwatch()..start();
    while (!server.refreshes.contains(true)) {
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(server.refreshes.first, isFalse);
  });
}

final class _FakeBackend implements SyncBackend {
  new(this.userId, this._endpoint);

  @override
  final String userId;
  final Uri _endpoint;
  bool isEndpointBroken = false;
  @override
  Uri get endpoint => isEndpointBroken ? throw StateError('x') : _endpoint;

  /// 있으면 요청을 받은 뒤 완료될 때까지 응답하지 않는다.
  Completer<void>? hold;
  final isHeld = Completer<void>();

  UploadFailure? failure;
  Map<String, String> rejects = const {};

  /// 이 id 가 들어 있으면 요청 전체를 거부한다.
  String? poison;
  final functions = <String>[];
  final sent = <SyncMutation>[];
  final refreshes = <bool>[];

  bool get isOffline => failure == UploadFailure.retry;
  set isOffline(bool value) => failure = value ? UploadFailure.retry : null;

  List<String> get accepted => [for (final mutation in sent) mutation.id];

  @override
  Future<String> accessToken({required bool refresh}) async {
    refreshes.add(refresh);
    return 'token';
  }

  @override
  Future<List<MutationResult>> upload(
    String function,
    List<SyncMutation> mutations,
  ) async {
    if (failure case final failure?) throw UploadException(failure);
    if (mutations.any((mutation) => mutation.id == poison)) {
      throw const UploadException(UploadFailure.badData);
    }
    functions.add(function);
    sent.addAll(mutations);
    if (hold case final hold?) {
      if (!isHeld.isCompleted) isHeld.complete();
      await hold.future;
    }
    return [
      for (final mutation in mutations)
        if (rejects[mutation.id] case final reason?)
          MutationResult(MutationStatus.rejected, reason: reason)
        else
          const MutationResult(MutationStatus.applied),
    ];
  }
}

final class _TestDatabase extends GeneratedDatabase {
  new(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  int get schemaVersion => 1;
}
