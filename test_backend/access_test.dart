import 'package:flutter_test/flutter_test.dart';

import 'support/backend.dart';

const _tables = ['profiles', 'groups', 'group_members', 'group_invites'];

void main() {
  late TestUser owner;
  late TestUser member;
  late TestUser outsider;
  late String groupId;
  late String code;

  setUpAll(() async {
    [owner, member, outsider] = await signInMany(3);
    groupId = await createGroup(owner);
    code = await inviteCode(owner, groupId);
    expect(await join(member, code), 'joined');
  });

  /// 소유자가 보는 그룹의 전체 상태. 공격 뒤에 바뀌지 않아야 한다.
  Future<String> snapshot() async => [
    for (final table in ['profiles', 'groups', 'group_members'])
      (await owner.select('$table?select=*&order=id')).body,
    await inviteCode(owner, groupId),
  ].toString();

  List<String> readAttempts() => [
    'groups?id=eq.$groupId',
    'groups?select=*,group_members(*,profiles(*))',
    'group_members?group_id=eq.$groupId',
    'group_members?select=*,groups(*),profiles(*)',
    'profiles?id=eq.${owner.id}',
    'profiles?select=*,group_members(*)&id=eq.${owner.id}',
  ];

  test('외부인은 그룹 id 를 알아도 아무것도 읽지 못한다', () async {
    for (final query in readAttempts()) {
      final stolen = await outsider.select(query);
      expect(stolen.status, 200, reason: query);
      expect(stolen.rows, isEmpty, reason: query);
      expect((await member.select(query)).rows, isNotEmpty, reason: query);
    }
    expect((await outsider.select('profiles')).rows, hasLength(1));
    for (final user in [owner, member, outsider]) {
      expect((await user.select('group_invites')).status, 403);
    }
  });

  test('구성원도 외부인도 테이블에 직접 쓰지 못한다', () async {
    final before = await snapshot();
    for (final user in [member, outsider]) {
      final rows = <String, Map<String, Object?>>{
        'profiles': {'id': user.id, 'display_name': '침입'},
        'groups': {'id': newUuid(), 'name': '침입'},
        'group_members': {
          'id': newUuid(),
          'group_id': groupId,
          'user_id': outsider.id,
          'role': 'member',
        },
        'group_invites': {
          'group_id': groupId,
          'code': 'AAAAAAAA',
          'expires_at': '2099-01-01',
          'max_uses': 10,
        },
      };
      final changes = <String, Map<String, Object?>>{
        'profiles': {'display_name': '침입'},
        'groups': {'name': '침입'},
        'group_members': {'role': 'owner'},
        'group_invites': {'max_uses': 1000},
      };
      for (final table in _tables) {
        final path = '/rest/v1/$table';
        final replies = [
          await send('POST', path, body: rows[table], token: user.token),
          await send(
            'PATCH',
            '$path?id=not.is.null',
            body: changes[table],
            token: user.token,
          ),
          await send('DELETE', '$path?id=not.is.null', token: user.token),
        ];
        expect(replies.map((r) => r.status), everyElement(403), reason: table);
      }
    }
    expect(await snapshot(), before);
  });

  test('로그인하지 않으면 조회도 RPC 도 할 수 없다', () async {
    for (final table in _tables) {
      expect((await send('GET', '/rest/v1/$table')).status, 401, reason: table);
    }
    final group = {'group_id': groupId};
    final calls = <String, Map<String, Object?>>{
      'save_profile': {'name': 'x'},
      'create_group': {...group, 'member_id': newUuid(), 'name': 'x'},
      'rename_group': {...group, 'name': 'x'},
      'delete_group': group,
      'leave_group': group,
      'remove_member': {...group, 'user_id': member.id},
      'transfer_ownership': {...group, 'user_id': member.id},
      'get_or_create_invite': group,
      'revoke_invite': group,
      'accept_invite': {'member_id': newUuid(), 'code': code},
      'delete_account': {},
    };
    for (final MapEntry(key: name, value: body) in calls.entries) {
      final reply = await send('POST', '/rest/v1/rpc/$name', body: body);
      expect(reply.status, 401, reason: '$name $reply');
    }
  });

  test('내부 함수는 API 로 부를 수 없다', () async {
    for (final name in ['my_group_ids', 'close_group', 'revoke_invites']) {
      final reply = await outsider.rpc(name, {'target': groupId});
      expect(reply.status, 404, reason: '$name $reply');
    }
  });

  test('계정을 지우면 남은 토큰으로 아무것도 할 수 없다', () async {
    final leaver = await signIn(name: '떠나는 사람');
    expect(await join(leaver, code), 'joined');
    expect((await leaver.rpc('delete_account')).isOk, isTrue);

    expect((await leaver.select('groups')).rows, isEmpty);
    expect((await leaver.select('group_members')).rows, isEmpty);
    expect(
      (await leaver.rpc('save_profile', {'name': 'x'})).reason,
      'not_authenticated',
    );
    final names = await owner.select('profiles?select=display_name');
    expect(names.body.toString(), isNot(contains('떠나는 사람')));
  });
}
