import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/backend.dart';

/// QA 추가 검사(2단계 AC14, AC16, 이름). AC11 은 access_test 에 있다.
void main() {
  test('AC14 내보낸 구성원은 기존 토큰·기존 코드를 쓸 수 없고 행은 남는다', () async {
    final [owner, member] = await signInMany(2);
    final groupId = await createGroup(owner);
    final code = await inviteCode(owner, groupId);
    expect(await join(member, code), 'joined');
    expect((await member.select('groups')).rows, hasLength(1));

    final removed = await owner.rpc('remove_member', {
      'group_id': groupId,
      'user_id': member.id,
    });
    expect(removed.isOk, isTrue, reason: '$removed');

    expect((await member.select('groups')).rows, isEmpty);
    expect((await member.select('group_members')).rows, isEmpty);
    expect(await join(member, code), 'invalid');
    final rows = (await owner.select('group_members?user_id=eq.${member.id}'))
        .rows;
    expect(rows, hasLength(1));
    expect((rows.single! as Map<String, Object?>)['deleted_at'], isNotNull);
  });

  test('AC16 계정 삭제: 소유권 승계, 이름 제거, 같은 이메일 재가입은 새 id', () async {
    final [owner, member] = await signInMany(2);
    final groupId = await createGroup(owner);
    expect(await join(member, await inviteCode(owner, groupId)), 'joined');
    expect((await owner.rpc('delete_account')).isOk, isTrue);

    final owners = (await member.select(
      'group_members?role=eq.owner&deleted_at=is.null',
    )).rows;
    expect((owners.single! as Map<String, Object?>)['user_id'], member.id);
    expect((await owner.select('groups')).rows, isEmpty);
    expect((await owner.select('group_members')).rows, isEmpty);
    expect(
      (await owner.rpc('save_profile', {'name': 'x'})).reason,
      'not_authenticated',
    );
    final mine = (await owner.select('profiles')).rows;
    expect(mine.toString(), isNot(contains('테스트')));

    // 지운 계정의 메일이 남아 있으므로 지우고 새 코드를 기다린다.
    final http = HttpClient();
    final delete = await http.deleteUrl(
      Uri.parse('http://127.0.0.1:54324/api/v1/search?query=to:${owner.email}'),
    );
    await (await delete.close()).drain<void>();
    http.close();
    final again = await requestCode(owner.email);
    expect(again.isOk, isTrue, reason: '$again');
    final session = await verifyCode(
      owner.email,
      (await readMail(owner.email)).code,
    );
    expect(session.isOk, isTrue, reason: '$session');
    final id = (session.json['user']! as Map<String, Object?>)['id'];
    expect(id, isNot(owner.id));
  });

  test('서버는 보이지 않는 이름을 거부한다', () async {
    final user = await signIn(name: null);
    for (final (label, name) in [
      ('NBSP', '\u00A0'),
      ('전각 공백', '\u3000'),
      ('word joiner', '\u2060'),
      ('한글 채움 문자', '\u3164'),
    ]) {
      final reply = await user.rpc('save_profile', {'name': name});
      expect(reply.reason, 'invalid_name', reason: label);
    }
  });
}
