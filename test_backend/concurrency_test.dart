import 'package:flutter_test/flutter_test.dart';

import 'support/backend.dart';

void main() {
  test('동시에 참여해도 초대 횟수와 정원을 넘지 않는다', () async {
    final [owner, ...users] = await signInMany(24);
    final groupId = await createGroup(owner);
    final code = await inviteCode(owner, groupId);
    for (final user in users.take(9)) {
      expect(await join(user, code), 'joined');
    }

    // 남은 횟수 1에 5명이 동시에 참여한다.
    final contenders = users.sublist(9, 14);
    final results = await Future.wait(contenders.map((u) => join(u, code)));
    expect(_count(results), {'joined': 1, 'invalid': 4});

    // 구성원 11명에서 8명을 더 받아 정원 20명까지 1자리만 남긴다.
    final second = await inviteCode(owner, groupId);
    expect(second, isNot(code));
    for (final user in users.sublist(14, 22)) {
      expect(await join(user, second), 'joined');
    }
    final losers = [
      for (final (i, user) in contenders.indexed)
        if (results[i] != 'joined') user,
      users[22],
    ];
    final last = await Future.wait(losers.map((u) => join(u, second)));
    expect(_count(last), {'joined': 1, 'group_full': 4});

    final live = await owner.select('group_members?deleted_at=is.null');
    expect(live.rows, hasLength(20));
  });

  test('틀린 코드를 동시에 보내도 10회까지만 확인해 준다', () async {
    final guesser = await signIn();
    final results = await Future.wait([
      for (var i = 0; i < 30; i++) join(guesser, 'ZZZZZZZZ'),
    ]);
    expect(_count(results), {'invalid': 10, 'rate_limited': 20});
  });

  test('같은 요청을 동시에 다시 보내도 그룹은 하나다', () async {
    final owner = await signIn();
    final request = {
      'group_id': newUuid(),
      'member_id': newUuid(),
      'name': '우리집',
    };
    final replies = await Future.wait([
      for (var i = 0; i < 5; i++) owner.rpc('create_group', request),
    ]);
    expect(replies.map((r) => r.isOk), everyElement(isTrue));
    expect((await owner.select('groups')).rows, hasLength(1));
    expect((await owner.select('group_members')).rows, hasLength(1));
  });

  test('소유자가 계정을 지우는 동안 참여해도 그룹에는 소유자가 있다', () async {
    for (var round = 0; round < 5; round++) {
      final [owner, member, joiner] = await signInMany(3);
      final groupId = await createGroup(owner);
      final code = await inviteCode(owner, groupId);
      await join(member, code);

      final replies = await Future.wait([
        owner.rpc('delete_account'),
        joiner.rpc('accept_invite', {'member_id': newUuid(), 'code': code}),
        member.rpc('leave_group', {'group_id': groupId}),
      ]);
      expect(replies.first.isOk, isTrue, reason: '${replies.first}');

      for (final user in [member, joiner]) {
        final groups = await user.select('groups');
        if (groups.rows.isEmpty) continue;
        final owners = await user.select(
          'group_members?role=eq.owner&deleted_at=is.null',
        );
        expect(owners.rows, hasLength(1));
      }
    }
  });
}

Map<String, int> _count(List<String> values) => {
  for (final value in values.toSet())
    value: values.where((v) => v == value).length,
};
