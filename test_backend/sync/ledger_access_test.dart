import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../support/backend.dart';
import '../support/ledger.dart';
import '../support/sync_probe.dart';

/// 가계부의 침투 시험(docs/stages/stage-4.md AC5·AC6). PowerSync 는 RLS 를 거치지
/// 않으므로 CI 에서 매번 실행한다.
void main() {
  int entries(SyncedRows rows) => rows['ledger_entries']?.length ?? 0;
  int former(SyncedRows rows) => rows['former_members']?.length ?? 0;

  /// A 와 B 의 그룹. 지출 3개, 송금 1개, 나간 사람 D 1명이 있다.
  Future<
    ({TestUser a, TestUser b, TestUser d, String groupId, List<String> ids})
  >
  openLedger() async {
    final [a, b, d] = await signInMany(3);
    final groupId = await createGroup(a);
    final code = await inviteCode(a, groupId);
    await join(b, code);
    await join(d, code);
    final ids = [for (var i = 0; i < 4; i++) newUuid()];
    for (final (index, id) in ids.indexed) {
      final data = index == 3
          ? transferData(groupId, b, a)
          : expenseData(groupId, a, shares: {a.id: 4000, d.id: 6000});
      expect(outcomeOf(await changeLedger(a, 'put', id, data)), 'applied');
    }
    await d.rpc('leave_group', {'group_id': groupId});
    return (a: a, b: b, d: d, groupId: groupId, ids: ids);
  }

  test('구성원만 지출과 나간 사람의 이름을 받는다', () async {
    final (:a, :b, :d, :groupId, :ids) = await openLedger();
    final c = await signIn();
    final own = await createGroup(c);
    final ownEntry = newUuid();
    await changeLedger(c, 'put', ownEntry, expenseData(own, c));

    for (final member in [a, b]) {
      final rows = await pullUntil(
        member.token,
        (rows) => entries(rows) == 4 && former(rows) == 1,
      );
      expect(rows['ledger_entries']!.keys, unorderedEquals(ids));
      final person = rows['former_members']!.values.single;
      expect(person, {
        'id': isNotEmpty,
        'group_id': groupId,
        'user_id': d.id,
        'name': '테스트',
      });
      // 나간 사람의 프로필은 보내지 않는다.
      expect(rows['profiles']!.keys, unorderedEquals([a.id, b.id]));
      expect(rows.keys, isNot(contains('ledger_revisions')));
    }

    await a.rpc('remove_member', {'group_id': groupId, 'user_id': b.id});
    final secrets = [groupId, a.id, ...ids];
    void expectNoSecrets(SyncedRows rows) {
      final text = jsonEncode(rows);
      for (final secret in secrets) {
        expect(text, isNot(contains(secret)));
      }
    }

    for (final removed in [b, d]) {
      final rows = await pullUntil(removed.token, (rows) => entries(rows) == 0);
      expect(former(rows), 0);
      expectNoSecrets(rows);
    }
    final outsider = await pullUntil(c.token, (rows) => entries(rows) == 1);
    expect(outsider['ledger_entries']!.keys, [ownEntry]);
    expect(former(outsider), 0);
    expectNoSecrets(outsider);
    // 지어낸 매개변수로 범위를 넓힐 수 없다.
    final forged = await pullAll(
      c.token,
      parameters: {'user_id': a.id, 'my_group_ids': groupId},
    );
    expect(entries(forged), 1);
    expectNoSecrets(forged);
    await expectLater(
      pullAll(null),
      throwsA(isA<SyncDenied>().having((e) => e.status, 'status', 401)),
    );
    final kept = await pullUntil(a.token, (rows) => former(rows) == 2);
    expect(entries(kept), 4);
  });

  test('REST 로는 구성원도 외부인도 새 테이블을 읽거나 쓸 수 없다', () async {
    final (:a, b: _, d: _, groupId: _, :ids) = await openLedger();
    final c = await signIn();
    for (final user in [a, c]) {
      for (final table in [
        'ledger_entries',
        'former_members',
        'ledger_revisions',
      ]) {
        final path = '/rest/v1/$table';
        final replies = [
          await user.select('$table?select=*'),
          await send('POST', path, token: user.token, body: {'id': newUuid()}),
          await send(
            'PATCH',
            '$path?id=eq.${ids.first}',
            token: user.token,
            body: {'id': newUuid()},
          ),
          await send('DELETE', '$path?id=eq.${ids.first}', token: user.token),
        ];
        // private 스키마의 테이블은 아예 없는 것으로 보인다.
        final denied = table == 'ledger_revisions' ? 404 : 403;
        for (final reply in replies) {
          expect(reply.status, denied, reason: '$table $reply');
        }
      }
    }
  });

  test('외부인과 내보낸 사람은 추가·수정·삭제·되살리기를 할 수 없다', () async {
    final (:a, :b, d: _, :groupId, :ids) = await openLedger();
    final c = await signIn();
    final [live, deleted, ...] = ids;
    await changeLedger(a, 'patch', deleted, {'deleted_at': 'x'});
    final otherGroup = await createGroup(b);

    // 구성원이라도 다른 그룹으로 가로채거나, 종류나 적은 사람을 바꿀 수 없다.
    Future<Object?> attempt(
      TestUser user,
      String op,
      Map<String, Object?> data,
    ) async => outcomeOf(await changeLedger(user, op, live, data));
    expect(await attempt(b, 'put', expenseData(otherGroup, b)), 'not_allowed');
    expect(await attempt(b, 'patch', {'group_id': otherGroup}), 'not_allowed');
    expect(await attempt(b, 'patch', {'kind': 'transfer'}), 'invalid');
    expect(await attempt(b, 'patch', {'created_by': b.id}), 'applied');

    final before = await pullUntil(
      a.token,
      (rows) => rows['ledger_entries']?[deleted]?['deleted_at'] != null,
    );
    expect(before['ledger_entries']![live], containsPair('created_by', a.id));
    final revision = before['ledger_entries']![live]!['revision'];

    await a.rpc('remove_member', {'group_id': groupId, 'user_id': b.id});
    for (final intruder in [b, c]) {
      final replies = [
        await changeLedger(
          intruder,
          'put',
          newUuid(),
          expenseData(groupId, intruder),
        ),
        await changeLedger(
          intruder,
          'patch',
          live,
          {
            'amount': 1,
            'shares': jsonEncode({a.id: 1}),
            'revision': newUuid(),
          },
          previous: {'revision': revision},
        ),
        await changeLedger(intruder, 'patch', live, {'deleted_at': 'x'}),
        await changeLedger(intruder, 'patch', deleted, {'deleted_at': null}),
      ];
      expect(replies.map(outcomeOf), everyElement('not_allowed'));
    }
    final posing = await changeLedger(c, 'patch', live, {
      'title': '침입',
    }, as: a.id);
    expect(posing.reason, 'wrong_user');
    final anonymous = await send(
      'POST',
      '/rest/v1/rpc/apply_ledger_changes',
      body: {'user_id': a.id, 'changes': <Object>[]},
    );
    expect(anonymous.status, 401);

    final after = await pullUntil(a.token, (rows) => former(rows) == 2);
    expect(after['ledger_entries'], before['ledger_entries']);
  });

  test('컬럼의 형식: 금액은 정수, 날짜와 몫은 글자로 내려온다', () async {
    final a = await signIn();
    final groupId = await createGroup(a);
    final id = newUuid();
    await changeLedger(a, 'put', id, {
      ...expenseData(groupId, a),
      'amount': 7000.0,
      'shares': '{"${a.id}": 7000.0}',
    });
    final rows = await pullUntil(a.token, (rows) => entries(rows) == 1);
    final row = rows['ledger_entries']![id]!;
    expect(row['amount'], same(7000));
    expect(row['spent_on'], '2026-12-24');
    expect(jsonDecode(row['shares']! as String), {a.id: 7000});
    expect(row['shares'], isNot(contains('.')));
  });
}
