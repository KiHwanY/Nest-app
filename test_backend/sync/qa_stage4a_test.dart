import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/sync/sync_engine.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/ledger.dart';
import '../support/sync_probe.dart';

/// QA 가 4a 의 AC 에서 빠진 조건을 더한 시험(AC7, AC13, AC17, AC18).
void main() {
  Future<void> edit(
    Device device,
    String groupId,
    String id, {
    LedgerCategory? category,
    String? title,
    String? paidBy,
    int? amount,
  }) async {
    final base = (await device.ledger(groupId).find(id))!;
    await device
        .ledger(groupId)
        .editExpense(
          id,
          ExpenseInput(
            amount: amount ?? base.amount,
            title: title ?? base.title,
            category: category ?? base.category,
            spentOn: base.spentOn,
            paidBy: paidBy ?? base.paidBy,
            shares: amount == null ? base.shares : {base.paidBy: amount},
          ),
          base: base,
        );
  }

  test('AC13: 카테고리, 낸 사람만 고친 것, 동시에 같은 지출 추가', () async {
    final (a, b, groupId) = await openPair();
    final [mom, dad] = [a.user.id, b.user.id];

    for (final isAFirst in [true, false]) {
      Future<void> reconnect() async {
        for (final device in isAFirst ? [a, b] : [b, a]) {
          device.isOnline = true;
          await device.waitForUpload();
        }
        await converge(a, b, groupId);
        await expectSameSettlement(a, b, groupId);
      }

      Future<LedgerEntry> resolve(
        Future<void> Function(String id) byA,
        Future<void> Function(String id) byB,
      ) async {
        final id = await a.spend(groupId, 10000, paidBy: mom, people: {mom});
        await converge(a, b, groupId);
        a.isOnline = false;
        b.isOnline = false;
        await byA(id);
        await byB(id);
        await reconnect();
        return (await a.entry(groupId, id))!;
      }

      var entry = await resolve(
        (id) => edit(a, groupId, id, category: LedgerCategory.dining),
        (id) => edit(b, groupId, id, category: LedgerCategory.health),
      );
      expect(
        entry.category,
        isAFirst ? LedgerCategory.health : LedgerCategory.dining,
      );

      entry = await resolve(
        (id) => edit(a, groupId, id, category: LedgerCategory.dining),
        (id) => edit(b, groupId, id, title: '피자'),
      );
      expect((entry.category, entry.title), (LedgerCategory.dining, '피자'));
      expect([...await a.rejections(), ...await b.rejections()], isEmpty);

      entry = await resolve(
        (id) => edit(a, groupId, id, paidBy: dad),
        (id) => edit(b, groupId, id, amount: 15000),
      );
      expect((
        entry.paidBy,
        entry.amount,
      ), isAFirst ? (dad, 10000) : (mom, 15000));
      final late = isAFirst ? b : a;
      expect([for (final r in await late.rejections()) r.reason], ['conflict']);
      await late.engine.dismissRejections({entry.id});

      // 같은 내용을 두 사람이 각각 적으면 둘 다 남는다.
      final before = await a.count('ledger_entries');
      a.isOnline = false;
      b.isOnline = false;
      await a.spend(groupId, 7000, paidBy: mom, people: {mom, dad});
      await b.spend(groupId, 7000, paidBy: mom, people: {mom, dad});
      await reconnect();
      expect(await a.count('ledger_entries'), before + 2);
      expect([...await a.rejections(), ...await b.rejections()], isEmpty);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('AC7: 수정으로 틀린 값을 보내도 invalid 이고 행이 그대로다', () async {
    final a = await signIn();
    final groupId = await createGroup(a);
    final id = newUuid();
    final data = expenseData(groupId, a);
    expect(outcomeOf(await changeLedger(a, 'put', id, data)), 'applied');
    final before = await pullUntil(
      a.token,
      (rows) => rows['ledger_entries']?.length == 1,
    );
    String won(num value) => jsonEncode({a.id: value});
    for (final wrong in <Map<String, Object?>>[
      {'amount': 0, 'shares': won(0)},
      {'amount': -1, 'shares': won(-1)},
      {'amount': 1000000000, 'shares': won(1000000000)},
      {'amount': 1.5, 'shares': won(1.5)},
      {'amount': '10', 'shares': won(10)},
      {'shares': won(9999)},
      {'shares': won(10001)},
      {'shares': '{}'},
      {
        'shares': jsonEncode({newUuid(): 10000}),
      },
      {'paid_by': newUuid()},
    ]) {
      final reply = await changeLedger(
        a,
        'patch',
        id,
        {...wrong, 'title': '바뀌면 안 됨', 'revision': newUuid()},
        previous: {'revision': data['revision']},
      );
      expect(outcomeOf(reply), 'invalid', reason: '$wrong');
    }
    final after = await pullAll(a.token);
    expect(after['ledger_entries'], before['ledger_entries']);
  });

  test('AC17: 계정 삭제 전에 오프라인에서 적은 지출이 반영되고 이름은 서버에 없다', () async {
    final name = 'qa실명${newUuid().substring(24)}';
    final a = await Device.open();
    final b = await Device.open();
    await a.signIn('엄마');
    await b.signIn(name);
    final [mom, dad] = [a.user.id, b.user.id];
    // 전에 나간 그룹, 전에 내보내진 그룹, 지금 속한 그룹.
    final groups = [for (var i = 0; i < 3; i++) await createGroup(a.user)];
    for (final id in groups) {
      await join(b.user, await inviteCode(a.user, id));
      await a.waitForGroup(id);
    }
    await b.user.rpc('leave_group', {'group_id': groups[0]});
    await a.user.rpc('remove_member', {'group_id': groups[1], 'user_id': dad});

    a.isOnline = false;
    final late = [
      for (final id in groups)
        await a.spend(id, 2000, paidBy: mom, people: {mom, dad}),
    ];
    expect((await b.user.rpc('delete_account')).isOk, isTrue);
    a.isOnline = true;
    await a.waitForUpload();
    await a.waitUntil(() async {
      final names = [
        for (final row in await a.rows('former_members')) row['name'],
      ];
      return names.length == 3 && names.every((n) => n == '탈퇴한 구성원');
    });
    expect(await a.rejections(), isEmpty);
    for (final (index, id) in groups.indexed) {
      expect((await a.entry(id, late[index]))!.amount, 2000);
      expect(await a.balances(id), {mom: 1000, dad: -1000});
    }

    final dump = await Process.run('docker', [
      'exec',
      'supabase_db_nest',
      'pg_dump',
      '-U',
      'postgres',
      '--data-only',
      '--schema=public',
      '--schema=private',
      '--schema=auth',
      'postgres',
    ], stdoutEncoding: utf8);
    expect(dump.exitCode, 0);
    expect(dump.stdout, contains('탈퇴한 구성원'));
    expect(dump.stdout, isNot(contains(name)));
  });

  test('AC18: 세션이 거부된 뒤에도 이 휴대폰 목록의 값은 그대로다', () async {
    final device = await Device.open();
    await device.database.customStatement(
      'INSERT INTO local_shopping_items (id, name, updated_at) '
      "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
    );
    final local = await device.rows('local_shopping_items');
    for (final policy in [UnsentPolicy.discard, UnsentPolicy.hide]) {
      await device.signIn('엄마');
      final first = device.user;
      final groupId = await createGroup(first);
      await device.waitForGroup(groupId);
      device.isOnline = false;
      for (final amount in [200, 300]) {
        await device.spend(
          groupId,
          amount,
          paidBy: first.id,
          people: {first.id},
        );
      }
      await device.engine.endSession(unsent: policy);
      device.isOnline = true;
      await device.signIn('아빠');
      final own = await createGroup(device.user);
      await device.waitForGroup(own);
      for (final table in ['ledger_entries', 'former_members']) {
        expect(await device.rows(table), isEmpty);
        expect((await pullAll(device.user.token))[table], isNull);
        expect((await pullAll(first.token))[table], isNull);
      }
      expect(await device.rows('local_shopping_items'), local);
      await device.engine.endSession(unsent: UnsentPolicy.discard);
    }
  });
}
