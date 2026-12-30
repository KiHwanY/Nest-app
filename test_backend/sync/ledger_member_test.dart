import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/ledger_repository.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/sync/sync_engine.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/ledger.dart';
import '../support/sync_probe.dart';

/// 구성원이 나가거나 계정이 바뀌어도 정산이 유지되고 섞이지 않는지 확인한다.
void main() {
  Future<List<Object?>> formerNames(Device device) async => [
    for (final row in await device.rows('former_members')) row['name'],
  ];

  for (final (name, leave)
      in <(String, Future<void> Function(TestUser, TestUser, String))>[
        ('나가기', (_, b, g) => b.rpc('leave_group', {'group_id': g})),
        (
          '내보내기',
          (a, b, g) => a.rpc('remove_member', {'group_id': g, 'user_id': b.id}),
        ),
      ]) {
    test('$name: 잔액과 이름이 남고, 다시 참여하면 이어진다', () async {
      final (a, b, groupId) = await openPair();
      final [mom, dad] = [a.user.id, b.user.id];
      await a.spend(groupId, 10000, paidBy: mom, people: {mom, dad});
      await b.spend(groupId, 3000, paidBy: dad, people: {mom, dad});
      await converge(a, b, groupId);
      final before = await a.balances(groupId);
      expect(before, {mom: 3500, dad: -3500});

      // 아빠가 나가기 전에 엄마가 오프라인에서 적은 지출은 나중에 닿는다.
      a.isOnline = false;
      final late = await a.spend(
        groupId,
        2000,
        paidBy: mom,
        people: {mom, dad},
      );
      await leave(a.user, b.user, groupId);
      await b.waitUntil(() async => await b.count('ledger_entries') == 0);
      expect(await b.count('former_members'), 0);
      await b.user.rpc('save_profile', {'name': '새 이름'});

      a.isOnline = true;
      await a.waitForUpload();
      await a.waitUntil(() async => (await formerNames(a)).isNotEmpty);
      expect(await formerNames(a), ['아빠'], reason: '나갈 때의 이름');
      expect(await a.rejections(), isEmpty);
      expect((await a.entry(groupId, late))!.amount, 2000);
      expect(await a.balances(groupId), {mom: 4500, dad: -4500});

      await join(b.user, await inviteCode(a.user, groupId, renew: true));
      await b.waitForGroup(groupId);
      await converge(a, b, groupId);
      expect(await formerNames(a), isEmpty);
      expect(await b.balances(groupId), {mom: 4500, dad: -4500});
    });
  }

  test('계정 삭제: 정산은 남고 전에 나간 그룹에서도 이름이 사라진다', () async {
    final (a, b, groupId) = await openPair();
    final [mom, dad] = [a.user.id, b.user.id];
    final other = await createGroup(a.user);
    await join(b.user, await inviteCode(a.user, other));
    await b.waitForGroup(other);
    for (final id in [groupId, other]) {
      await b.spend(id, 10000, paidBy: dad, people: {mom, dad});
    }
    await b.waitForUpload();
    await b.user.rpc('leave_group', {'group_id': other});
    await a.waitUntil(
      () async =>
          await a.count('ledger_entries') == 2 &&
          (await formerNames(a)).length == 1,
    );
    expect(await formerNames(a), ['아빠']);

    expect((await b.user.rpc('delete_account')).isOk, isTrue);
    await a.waitUntil(
      () async => (await formerNames(a)).where((n) => n != '아빠').length == 2,
    );
    expect(await formerNames(a), everyElement('탈퇴한 구성원'));
    for (final id in [groupId, other]) {
      expect(await a.balances(id), {mom: -5000, dad: 5000});
    }
    final rows = await pullAll(a.user.token);
    expect('$rows', isNot(contains('아빠')));
  });

  test('계정이 바뀌면 앞사람의 가계부를 보지도 올리지도 않는다', () async {
    final device = await Device.open();
    await device.database.customStatement(
      'INSERT INTO local_shopping_items (id, name, updated_at) '
      "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
    );
    for (final policy in [UnsentPolicy.discard, UnsentPolicy.hide]) {
      await device.signIn('엄마');
      final first = device.user;
      final groupId = await createGroup(first);
      await device.waitForGroup(groupId);
      final sent = await device.spend(
        groupId,
        100,
        paidBy: first.id,
        people: {first.id},
      );
      await device.waitForUpload();
      device.isOnline = false;
      for (final amount in [200, 300]) {
        await device.spend(
          groupId,
          amount,
          paidBy: first.id,
          people: {first.id},
        );
      }
      final isCleared = await device.engine.endSession(unsent: policy);
      expect(isCleared, policy == UnsentPolicy.discard);
      await expectLater(
        device.spend(groupId, 1, paidBy: first.id, people: {first.id}),
        throwsA(isA<LedgerGoneException>()),
      );

      device.isOnline = true;
      await device.signIn('아빠');
      final own = await createGroup(device.user);
      await device.waitForGroup(own);
      expect(await device.count('ledger_entries'), 0);
      expect(await device.engine.pendingRecords(), 0);
      final server = await pullAll(first.token);
      expect(server['ledger_entries']!.keys, [sent]);
      expect(await device.rows('local_shopping_items'), hasLength(1));
      expect(await device.rejections(), isEmpty);
      await device.engine.endSession(unsent: UnsentPolicy.discard);
    }
  });

  test('장보기와 가계부가 섞인 150건에서 거부된 3건만 빠진다', () async {
    final (a, _, groupId) = await openPair();
    final mom = a.user.id;
    a.isOnline = false;
    for (var i = 0; i < 75; i++) {
      await a.add(groupId, '물건 $i');
      await a.spend(
        groupId,
        1000 + i,
        // 이 그룹에 있은 적 없는 사람은 서버가 거부한다.
        paidBy: i % 25 == 0 ? newUuid() : mom,
        people: {mom},
      );
    }
    expect(await a.engine.pendingRecords(), 150);
    a.isOnline = true;
    await a.waitForUpload();
    final rejections = await a.rejections();
    expect(rejections.map((r) => (r.table, r.reason)), [
      for (var i = 0; i < 3; i++) ('ledger_entries', 'invalid'),
    ]);
    final rows = await pullUntil(
      a.user.token,
      (rows) => rows['ledger_entries']?.length == 72,
    );
    expect(rows['shopping_items'], hasLength(75));
    await a.waitUntil(() async => await a.count('ledger_entries') == 72);
  });

  test('나간 그룹에 쓰면 저장하지 않는다', () async {
    final (_, b, groupId) = await openPair();
    await b.user.rpc('leave_group', {'group_id': groupId});
    await b.waitUntil(() async => await b.count('groups') == 0);
    await expectLater(
      b.spend(groupId, 1, paidBy: b.user.id, people: {b.user.id}),
      throwsA(isA<LedgerGoneException>()),
    );
    await expectLater(
      b.add(groupId, '우유'),
      throwsA(isA<ShoppingListGoneException>()),
    );
    expect(await b.engine.pendingRecords(), 0);
  });
}
