import 'package:flutter_test/flutter_test.dart';

import '../support/backend.dart';
import '../support/sync_probe.dart';

void main() {
  Future<Reply> change(
    TestUser user,
    String op,
    String id,
    Map<String, Object?> data, {
    String? as,
  }) => user.rpc('apply_shopping_changes', {
    'user_id': as ?? user.id,
    'changes': [
      {'op': op, 'id': id, 'data': data},
    ],
  });

  Object? outcome(Reply reply) {
    final result = reply.rows.single! as Map<String, Object?>;
    return result['reason'] ?? result['status'];
  }

  test('외부인과 내보낸 사람은 추가·수정·삭제·되살리기를 할 수 없다', () async {
    final [a, b, c] = await signInMany(3);
    final groupId = await createGroup(a);
    await join(b, await inviteCode(a, groupId));
    final otherGroup = await createGroup(b);
    final [live, deleted] = [newUuid(), newUuid()];
    for (final id in [live, deleted]) {
      final reply = await change(a, 'put', id, {
        'group_id': groupId,
        'name': '우유',
      });
      expect(outcome(reply), 'applied');
    }
    await change(a, 'patch', deleted, {'deleted_at': 'x'});

    // 구성원이라도 다른 그룹의 항목을 가로채거나 옮길 수 없다.
    final hijack = {'group_id': otherGroup, 'name': '가로채기'};
    expect(outcome(await change(b, 'put', live, hijack)), 'not_allowed');
    expect(outcome(await change(b, 'patch', live, hijack)), 'not_allowed');

    await a.rpc('remove_member', {'group_id': groupId, 'user_id': b.id});
    for (final intruder in [b, c]) {
      final replies = [
        await change(intruder, 'put', newUuid(), {
          'group_id': groupId,
          'name': '침입',
        }),
        await change(intruder, 'patch', live, {'name': '침입'}),
        await change(intruder, 'patch', live, {'deleted_at': 'x'}),
        await change(intruder, 'patch', deleted, {'deleted_at': null}),
      ];
      expect(replies.map(outcome), everyElement('not_allowed'));
    }

    // 다른 사람의 id 를 적으면 요청 전체를 거부한다.
    final forged = await change(c, 'patch', live, {'name': '침입'}, as: a.id);
    expect(forged.reason, 'wrong_user');
    final anonymous = await send(
      'POST',
      '/rest/v1/rpc/apply_shopping_changes',
      body: {'user_id': a.id, 'changes': <Object>[]},
    );
    expect(anonymous.status, 401);

    final rows = await pullUntil(
      a.token,
      (rows) => rows['group_members']?.length == 1,
    );
    final items = rows['shopping_items']!;
    expect(items.keys, unorderedEquals([live, deleted]));
    expect(items[live], containsPair('name', '우유'));
    expect(items[live], containsPair('group_id', groupId));
    expect(items[live], containsPair('deleted_at', null));
    expect(items[deleted]!['deleted_at'], isNotNull);
  });

  test('동시에 보내도 1,000개 한도를 넘지 않는다', () async {
    final [a, b] = await signInMany(2);
    final groupId = await createGroup(a);
    await join(b, await inviteCode(a, groupId));
    Future<Reply> addMany(TestUser user, int count) =>
        user.rpc('apply_shopping_changes', {
          'user_id': user.id,
          'changes': [
            for (var i = 0; i < count; i++)
              {
                'op': 'put',
                'id': newUuid(),
                'data': {'group_id': groupId, 'name': '채우기'},
              },
          ],
        });
    for (var i = 0; i < 9; i++) {
      expect((await addMany(a, 100)).isOk, isTrue);
    }
    final replies = await Future.wait([
      for (final user in [a, b, a, b]) addMany(user, 50),
    ]);
    final results = [
      for (final reply in replies) ...reply.rows.cast<Map<String, Object?>>(),
    ];
    expect(results.where((r) => r['status'] == 'applied'), hasLength(100));
    expect(
      results.where((r) => r['reason'] == 'limit_reached'),
      hasLength(100),
    );
  });
}
