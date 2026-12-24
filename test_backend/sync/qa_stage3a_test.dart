import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/sync_connection.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/sync_probe.dart';

/// 3a QA 에서 더한 경우: 여러 번 끊김, 100개가 넘는 큐, 나감·재참여, 담당자 정리,
/// 응답 유실 뒤 다른 기기의 삭제, 실제 세션 변화에 따른 연결.
void main() {
  Future<void> drained(Device device, [int seconds = 30]) => device.waitUntil(
    () async => await device.engine.pendingRecords() == 0,
    within: Duration(seconds: seconds),
  );

  Future<void> insertLocal(Device device) => device.database.customStatement(
    'INSERT INTO local_shopping_items (id, name, updated_at) '
    "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
  );

  test('두 기기에 변경이 쌓인 채 여러 번 끊겼다 이어져도 같아진다', () async {
    final (a, b, groupId) = await openPair();
    final shared = await a.add(groupId, '공유');
    await converge(a, b, groupId);

    final expected = <String>{};
    final deleted = <String>{};
    for (var round = 0; round < 5; round++) {
      a.isOnline = false;
      b.isOnline = false;
      final fromA = await a.add(groupId, 'A$round');
      await b.add(groupId, 'B$round');
      final temporary = await b.add(groupId, '지움$round');
      await b.list(groupId).softDelete({temporary});
      await a.list(groupId).setChecked(fromA, checked: true);
      await a
          .list(groupId)
          .edit(shared, ShoppingItemInput.parse(name: '공유$round'));
      await b.list(groupId).setChecked(shared, checked: round.isEven);
      expected.addAll(['✓ A$round', 'B$round']);
      deleted.add(temporary);
      if (round == 2) {
        await a.restart();
        await a.connect();
      }
      // 짧게 이었다가 올리는 도중에 다시 끊는다.
      a.isOnline = true;
      b.isOnline = true;
      await Future<void>.delayed(Duration(milliseconds: 30 * round));
      a.isOnline = false;
      b.isOnline = false;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      a.isOnline = true;
      b.isOnline = true;
      await converge(a, b, groupId);
    }

    final names = await a.names(groupId);
    // 마지막 회차(4)는 체크를 켰다.
    expect(names.toSet(), {...expected, '✓ 공유4'});
    expect(names, hasLength(11));
    expect(await b.names(groupId), names);
    expect(await a.count('shopping_items'), 16);
    final server = (await pullAll(a.user.token))['shopping_items']!;
    expect(server, hasLength(16));
    for (final id in deleted) {
      expect(server[id]!['deleted_at'], isNotNull);
    }
    expect(await a.engine.watchRejections().first, isEmpty);
    expect(await b.engine.watchRejections().first, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('100개가 넘는 큐를 올리는 중에 여러 번 끊겨도 빠짐과 중복이 없다', () async {
    final (a, b, groupId) = await openPair();
    a.isOnline = false;
    final ids = <String>[];
    for (var i = 0; i < 350; i++) {
      ids.add(await a.add(groupId, '항목$i'));
    }
    final list = a.list(groupId);
    for (var i = 0; i < 120; i++) {
      await list.setChecked(ids[i], checked: true);
    }
    await list.softDelete(ids.sublist(100, 140).toSet());
    await list.edit(ids[349], ShoppingItemInput.parse(name: '마지막'));
    expect(await a.engine.pendingRecords(), 350);
    final expected = await a.names(groupId);
    expect(expected, hasLength(310));

    final random = Random(3);
    var interruptions = 0;
    var previous = 350;
    a.isOnline = true;
    await a.connect();
    while (await a.engine.pendingRecords() > 0 && interruptions < 8) {
      await Future<void>.delayed(
        Duration(milliseconds: 40 + random.nextInt(120)),
      );
      a.isOnline = false;
      final left = await a.engine.pendingRecords();
      expect(left, lessThanOrEqualTo(previous));
      previous = left;
      interruptions++;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      a.isOnline = true;
    }
    await drained(a);
    await converge(a, b, groupId);

    // 완료 항목의 시각은 올라갈 때 서버가 다시 정한다. 이 시험처럼 같은 밀리초에
    // 체크한 항목끼리는 순서가 바뀔 수 있어 완료하지 않은 항목의 순서만 본다.
    final names = await a.names(groupId);
    expect(names, unorderedEquals(expected));
    expect(names.take(210), expected.take(210));
    expect(await b.names(groupId), names);
    expect((await pullAll(a.user.token))['shopping_items'], hasLength(350));
    expect(await a.engine.watchRejections().first, isEmpty);
    printOnFailure('끊은 횟수 $interruptions');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('내보내진 기기의 100개 넘는 큐가 모두 거부로 남고 뒤의 쓰기는 반영된다', () async {
    final (a, b, groupId) = await openPair();
    final own = await createGroup(b.user);
    await b.waitForGroup(own);
    b.isOnline = false;
    final ids = <String>[];
    for (var i = 0; i < 150; i++) {
      ids.add(await b.add(groupId, '보냄$i'));
    }
    // 100건 경계 뒤의 수정. 추가 거부 1건으로 남아야 한다.
    await b.list(groupId).edit(ids.first, ShoppingItemInput.parse(name: '고침'));
    await b.add(own, '달걀');
    await a.user.rpc('remove_member', {
      'group_id': groupId,
      'user_id': b.user.id,
    });
    b.isOnline = true;
    await drained(b);

    final rejections = await b.engine.watchRejections().first;
    expect(rejections, hasLength(150));
    expect(rejections.map((r) => r.kind).toSet(), {MutationKind.put});
    expect(rejections.map((r) => r.reason).toSet(), {'not_allowed'});
    expect(
      {for (final r in rejections) r.data['name']},
      // 거부 기록에는 보낼 때의 값이 아니라 기기에 남은 마지막 값이 담긴다.
      {'고침', for (var i = 1; i < 150; i++) '보냄$i'},
    );
    await b.waitUntil(() async => (await b.items(groupId)).isEmpty);
    expect(await b.names(own), ['달걀']);
    expect((await pullAll(a.user.token))['shopping_items'] ?? {}, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  for (final isOffline in [false, true]) {
    test('내보내면 그 그룹 행만 10초 안에 사라진다 (오프라인: $isOffline)', () async {
      final (a, b, groupId) = await openPair();
      final own = await createGroup(b.user);
      await b.waitForGroup(own);
      await b.add(own, '내 그룹 것');
      await a.add(groupId, '우유');
      await drained(a);
      await drained(b);
      await b.waitUntil(() async => await b.count('shopping_items') == 2);
      await insertLocal(b);
      final local = await b.rows('local_shopping_items');

      if (isOffline) b.isOnline = false;
      await a.user.rpc('remove_member', {
        'group_id': groupId,
        'user_id': b.user.id,
      });
      if (isOffline) {
        expect(await b.count('shopping_items'), 2);
        b.isOnline = true;
      }
      await b.waitUntil(() async => (await b.items(groupId)).isEmpty);

      expect((await b.rows('groups')).map((row) => row['id']), [own]);
      expect((await b.rows('group_members')).map((r) => r['group_id']), [own]);
      expect((await b.rows('profiles')).map((row) => row['id']), [b.user.id]);
      expect(await b.names(own), ['내 그룹 것']);
      expect(await b.rows('local_shopping_items'), local);
    });
  }

  test('내보내졌다가 다시 참여하면 목록이 중복 없이 돌아온다', () async {
    final (a, b, groupId) = await openPair();
    final id = await a.add(groupId, '우유');
    await a.list(groupId).setAssignee(id, b.user.id);
    await converge(a, b, groupId);
    await a.user.rpc('remove_member', {
      'group_id': groupId,
      'user_id': b.user.id,
    });
    await b.waitUntil(() async => await b.count('shopping_items') == 0);

    expect(
      await join(b.user, await inviteCode(a.user, groupId, renew: true)),
      'joined',
    );
    await b.waitForGroup(groupId);
    await converge(a, b, groupId);
    expect(await b.names(groupId), ['우유']);
    expect((await b.items(groupId)).single.assigneeId, isNull);
  });

  test('추가의 응답을 잃은 사이 다른 기기가 지우면 재전송이 되살리지 않는다', () async {
    final (a, b, groupId) = await openPair();
    a.http.repliesToLose = 1000;
    final id = await a.add(groupId, '우유');
    await b.waitUntil(() async => (await b.names(groupId)).contains('우유'));
    await b.list(groupId).softDelete({id});
    await drained(b);
    expect(await a.engine.pendingRecords(), 1);

    a.http.repliesToLose = 0;
    await converge(a, b, groupId);
    expect(await a.names(groupId), isEmpty);
    expect(await a.count('shopping_items'), 1);
    expect(await a.engine.watchRejections().first, isEmpty);
  });

  for (final exit in ['leave_group', 'remove_member', 'delete_account']) {
    test('담당 항목 2개가 있는 구성원이 $exit 하면 담당자가 0', () async {
      final (a, b, groupId) = await openPair();
      for (final name in ['하나', '둘']) {
        final id = await a.add(groupId, name);
        await a.list(groupId).setAssignee(id, b.user.id);
      }
      await converge(a, b, groupId);

      final reply = switch (exit) {
        'leave_group' => await b.user.rpc(exit, {'group_id': groupId}),
        'remove_member' => await a.user.rpc(exit, {
          'group_id': groupId,
          'user_id': b.user.id,
        }),
        _ => await b.user.rpc(exit),
      };
      expect(reply.isOk, isTrue, reason: '$reply');
      await a.waitUntil(
        () async =>
            (await a.items(groupId)).every((item) => item.assigneeId == null),
      );
      expect(await a.names(groupId), ['둘', '하나']);
    });
  }

  test('혼자인 소유자가 계정을 지우면 항목의 원래 이름이 남지 않는다', () async {
    final a = await Device.open();
    await a.signIn('엄마');
    final groupId = await createGroup(a.user);
    await a.waitForGroup(groupId);
    await a.add(groupId, '원래 이름 하나');
    final removed = await a.add(groupId, '원래 이름 둘');
    await a.list(groupId).softDelete({removed});
    await drained(a);
    expect((await a.user.rpc('delete_account')).isOk, isTrue);

    const query =
        "select count(*), count(*) filter (where name like '원래%' "
        'or quantity is not null or deleted_at is null) '
        'from public.shopping_items where group_id = ';
    final result = await Process.run('docker', [
      'exec',
      'supabase_db_nest',
      'psql',
      '-At',
      '-U',
      'postgres',
      '-c',
      "$query'$groupId'",
    ]);
    expect((result.stdout as String).trim(), '2|0');
  });

  test('인증 서버가 끊긴 채 토큰이 거부돼도 로그아웃하지 않고 이어진다', () async {
    final a = await Device.open();
    await a.signIn('엄마');
    final groupId = await createGroup(a.user);
    await a.engine.disconnect();
    a.http.isOn = false;
    final backend = _RejectedToken(a.backend);
    await a.engine.connect(backend);
    // 끊긴 갱신 한 번은 인증 라이브러리의 재시도 때문에 10초 넘게 걸린다.
    await a.waitUntil(
      () async => backend.failedRefreshes >= 1,
      within: const Duration(seconds: 30),
    );
    a.http.isOn = true;
    await a.waitUntil(
      () async => (await a.rows('groups')).isNotEmpty,
      within: const Duration(seconds: 30),
    );
    // 업로드는 같은 계정의 세션이 있어야만 된다.
    await a.add(groupId, '우유');
    await drained(a);
    // 전송이 끝나도 동기화 서비스에 반영되기까지 잠깐 걸린다.
    await pullUntil(
      a.user.token,
      (rows) => rows['shopping_items']?.length == 1,
    );
    // 안에서 30초씩 두 번 기다릴 수 있어 기본 제한 30초로는 모자란다.
  }, timeout: const Timeout(Duration(seconds: 90)));

  test('비운 직후 주인 기록이 남은 채 꺼져도 다른 계정에 넘어가지 않는다', () async {
    final device = await Device.open();
    await insertLocal(device);
    await device.signIn('엄마');
    final first = device.user;
    final groupId = await createGroup(first);
    await device.waitForGroup(groupId);
    device.isOnline = false;
    await device.add(groupId, '비밀');
    await device.engine.endSession(unsent: UnsentPolicy.discard);
    // 데이터와 큐는 비웠지만 주인 기록을 지우기 전에 앱이 꺼진 상태.
    await device.database.customStatement(
      'INSERT INTO sync_owner (id, account_id, is_suspended) '
      "VALUES ('owner', '${first.id}', 0)",
    );
    await device.restart();

    device.isOnline = true;
    await device.signIn('아빠');
    await device.waitUntil(
      () async => (await device.engine.watchState().first).hasSynced,
    );
    final state = await device.engine.watchState().first;
    expect((state.ownerId, state.pendingRecords), (device.user.id, 0));
    expect(await device.count('shopping_items'), 0);
    expect(await device.rows('local_shopping_items'), hasLength(1));
    expect((await pullAll(first.token))['shopping_items'] ?? {}, isEmpty);
  });

  test('세션 변화로 연결할 때 계정이 바뀌면 앞사람의 것이 넘어가지 않는다', () async {
    final device = await Device.open();
    await insertLocal(device);
    final http = device.http;
    final client = SupabaseClient(
      const String.fromEnvironment('SUPABASE_URL'),
      const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      httpClient: http,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    addTearDown(client.dispose);
    Future<TestUser> logIn() async {
      final email = newEmail();
      await client.auth.signInWithOtp(email: email);
      final reply = await client.auth.verifyOTP(
        email: email,
        token: (await readMail(email)).code,
        type: OtpType.email,
      );
      final user = TestUser(reply.user!.id, email, reply.session!.accessToken);
      await user.rpc('save_profile', {'name': '사람'});
      return user;
    }

    final connection = SyncConnection(
      client,
      device.engine,
      Uri.parse(const String.fromEnvironment('POWERSYNC_URL')),
    );
    addTearDown(connection.dispose);
    final first = await logIn();
    final groupId = await createGroup(first);
    await device.waitForGroup(groupId);
    // 올리기만 막는다.
    http.isOn = false;
    await device.add(groupId, '비밀');
    http
      ..isOn = true
      ..isFunctionMissing = true;
    await client.auth.signOut();
    await device.waitUntil(() async {
      final state = await device.engine.watchState().first;
      return state.phase == SyncPhase.off && state.isSuspended;
    });
    http.isFunctionMissing = false;

    final second = await logIn();
    await device.waitUntil(() async {
      final state = await device.engine.watchState().first;
      return state.ownerId == second.id && state.hasSynced;
    });
    expect(await device.engine.pendingRecords(), 0);
    expect(await device.count('shopping_items'), 0);
    expect(await device.count('groups'), 0);
    expect(await device.rows('local_shopping_items'), hasLength(1));
    expect((await pullAll(first.token))['shopping_items'] ?? {}, isEmpty);
  });
}

/// 갱신에 성공할 때까지 서명이 틀린 토큰을 주고, 실패한 갱신을 센다.
final class _RejectedToken implements SyncBackend {
  new(this._inner);

  final SyncBackend _inner;
  int failedRefreshes = 0;
  bool _isRefreshed = false;

  @override
  Uri get endpoint => _inner.endpoint;
  @override
  String get userId => _inner.userId;

  @override
  Future<String> accessToken({required bool refresh}) async {
    final String token;
    try {
      token = await _inner.accessToken(refresh: refresh);
    } on Object {
      failedRefreshes++;
      rethrow;
    }
    if (refresh) _isRefreshed = true;
    if (_isRefreshed) return token;
    return '${token.substring(0, token.length - 8)}AAAAAAAA';
  }

  @override
  Future<List<MutationResult>> upload(
    String function,
    List<SyncMutation> mutations,
  ) => _inner.upload(function, mutations);
}
