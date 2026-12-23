import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/sync_probe.dart';

void main() {
  Future<List<String>> reasons(Device device) async => [
    for (final rejection in await device.engine.watchRejections().first)
      rejection.reason,
  ];
  Future<void> drained(Device device) =>
      device.waitUntil(() async => await device.engine.pendingRecords() == 0);

  test('온라인이면 서로의 변경이 곧바로 보인다', () async {
    final (a, b, groupId) = await openPair();
    const limit = Duration(seconds: 5);
    final id = await a.add(groupId, '우유');
    await b.waitUntil(
      () async => (await b.names(groupId)).contains('우유'),
      within: limit,
    );
    await b.list(groupId).setChecked(id, checked: true);
    await a.waitUntil(
      () async => (await a.names(groupId)).contains('✓ 우유'),
      within: limit,
    );
    await a
        .list(groupId)
        .edit(id, ShoppingItemInput.parse(name: '우유', quantity: '2개'));
    await b.waitUntil(
      () async => (await b.names(groupId)).contains('✓ 우유 2개'),
      within: limit,
    );
  });

  test('오프라인에서 쓰고 앱을 껐다 켜도 재연결하면 모두 올라간다', () async {
    final (a, b, groupId) = await openPair();
    final [edited, checked, deleted] = [
      for (final name in ['수정', '체크', '삭제']) await a.add(groupId, name),
    ];
    await converge(a, b, groupId);

    a.isOnline = false;
    final list = a.list(groupId);
    for (final name in ['추가1', '추가2', '추가3']) {
      await a.add(groupId, name);
    }
    await list.edit(edited, ShoppingItemInput.parse(name: '수정됨'));
    await list.setChecked(checked, checked: true);
    await list.softDelete({deleted});
    const expected = ['추가3', '추가2', '추가1', '수정됨', '✓ 체크'];
    expect(await a.names(groupId), expected);

    await a.restart();
    expect(await a.names(groupId), expected);
    expect(await a.engine.pendingRecords(), 6);

    a.isOnline = true;
    await a.connect();
    await converge(a, b, groupId);
    expect(await b.names(groupId), expected);
    expect(await b.count('shopping_items'), 6);
  });

  test('내보내지면 기기에서 사라지고, 남은 쓰기는 큐를 막지 않는다', () async {
    final (a, b, groupId) = await openPair();
    final own = await createGroup(b.user);
    await b.waitForGroup(own);
    final id = await a.add(groupId, '우유');
    await converge(a, b, groupId);
    await b.database.customStatement(
      'INSERT INTO local_shopping_items (id, name, updated_at) '
      "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
    );

    b.isOnline = false;
    await b.add(groupId, '하나');
    await b.add(groupId, '둘');
    await b.list(groupId).edit(id, ShoppingItemInput.parse(name: '침입'));
    await b.add(own, '달걀');
    await a.user.rpc('remove_member', {
      'group_id': groupId,
      'user_id': b.user.id,
    });
    b.isOnline = true;
    await drained(b);
    await b.waitUntil(() async => (await b.items(groupId)).isEmpty);

    // 그룹의 흔적은 사라지고, 다른 그룹과 이 휴대폰의 목록은 그대로다.
    expect((await b.rows('groups')).map((row) => row['id']), [own]);
    expect(await b.count('group_members'), 1);
    expect(await b.count('profiles'), 1);
    expect(await b.names(own), ['달걀']);
    expect(await b.count('local_shopping_items'), 1);
    // 보내지 못한 것은 이유와 내용이 남는다.
    final rejections = await b.engine.watchRejections().first;
    expect(rejections, hasLength(3));
    expect(rejections.map((r) => r.reason).toSet(), {'not_allowed'});
    expect(
      {
        for (final rejection in rejections)
          if (rejection.kind == MutationKind.put) rejection.data['name'],
      },
      {'하나', '둘'},
    );
    final server = (await pullAll(a.user.token))['shopping_items']!;
    expect(server.values.map((row) => row['name']), ['우유']);

    await expectLater(
      b.add(groupId, '늦음'),
      throwsA(isA<ShoppingListGoneException>()),
    );
    expect(await b.engine.pendingRecords(), 0);
  });

  test('온라인인 구성원은 내보내지는 즉시 사라진다', () async {
    final (a, b, groupId) = await openPair();
    await a.add(groupId, '우유');
    await converge(a, b, groupId);
    await a.user.rpc('remove_member', {
      'group_id': groupId,
      'user_id': b.user.id,
    });
    await b.waitUntil(
      () async =>
          await b.count('shopping_items') == 0 && await b.count('groups') == 0,
    );
    expect(await a.names(groupId), ['우유']);
  });

  test('서버가 저장할 수 없는 글자와 한도 초과가 큐를 막지 않는다', () async {
    final a = await Device.open();
    await a.signIn('엄마');
    final groupId = await createGroup(a.user);
    await a.waitForGroup(groupId);

    // 입력 검사를 지나친 값이 들어와도 버티는지 본다.
    await a.database.customInsert(
      'INSERT INTO shopping_items (id, group_id, name, updated_at) '
      'VALUES (?, ?, ?, ?)',
      variables: [
        Variable(newUuid()),
        Variable(groupId),
        const Variable('우\u0000유'),
        const Variable('2026-01-01T00:00:00.000Z'),
      ],
    );
    await drained(a);
    await a.waitUntil(() async => (await a.names(groupId)).single == '우유');

    for (var i = 0; i < 10; i++) {
      final reply = await a.user.rpc('apply_shopping_changes', {
        'user_id': a.user.id,
        'changes': [
          for (var n = 0; n < (i == 9 ? 99 : 100); n++)
            {
              'op': 'put',
              'id': newUuid(),
              'data': {'group_id': groupId, 'name': '채우기'},
            },
        ],
      });
      expect(reply.isOk, isTrue);
    }
    await a.add(groupId, '1,001번째');
    await drained(a);
    expect(await reasons(a), ['limit_reached']);
    await a.waitUntil(() async => (await a.items(groupId)).length == 1000);
  });

  test('서버 함수가 없으면 변경을 버리지 않고 두었다가, 생기면 보낸다', () async {
    final (a, b, groupId) = await openPair();
    a.http.isFunctionMissing = true;
    await a.add(groupId, '우유');
    await a.waitUntil(
      () async => (await a.engine.watchState().first).phase == SyncPhase.failed,
    );
    expect(await a.engine.pendingRecords(), 1);
    expect(await reasons(a), isEmpty);

    a.http.isFunctionMissing = false;
    await converge(a, b, groupId);
    expect(await b.names(groupId), ['우유']);
  });

  test('동기화 서비스가 토큰을 거부하면 새 토큰으로 다시 연결한다', () async {
    final a = await Device.open();
    await a.signIn('엄마');
    final groupId = await createGroup(a.user);
    await a.engine.disconnect();
    final backend = _StaleTokenBackend(a.backend);
    await a.engine.connect(backend);
    await a.waitForGroup(groupId);
    expect(backend.refreshes.take(2), [false, true]);
  });
}

/// 갱신을 요청받기 전까지 서명이 틀린 토큰을 준다.
final class _StaleTokenBackend implements SyncBackend {
  new(this._inner);

  final SyncBackend _inner;
  final refreshes = <bool>[];

  @override
  Uri get endpoint => _inner.endpoint;
  @override
  String get userId => _inner.userId;

  @override
  Future<String> accessToken({required bool refresh}) async {
    refreshes.add(refresh);
    final token = await _inner.accessToken(refresh: refresh);
    if (refreshes.contains(true)) return token;
    return '${token.substring(0, token.length - 8)}AAAAAAAA';
  }

  @override
  Future<List<MutationResult>> upload(
    String function,
    List<SyncMutation> mutations,
  ) => _inner.upload(function, mutations);
}
