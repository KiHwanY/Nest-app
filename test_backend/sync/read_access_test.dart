import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../support/backend.dart';
import '../support/sync_probe.dart';

/// PowerSync 는 RLS 를 거치지 않는다. powersync/sync-config.yaml 의 조건이 다른
/// 가족의 데이터를 막는 유일한 방어선이므로 CI 에서 매번 실행한다.
void main() {
  int items(SyncedRows rows) => rows['shopping_items']?.length ?? 0;

  /// [rows] 어디에도 그 그룹의 흔적이 없어야 한다.
  void expectNothingOf(SyncedRows rows, List<String> secrets) {
    final text = jsonEncode(rows);
    for (final secret in secrets) {
      expect(text, isNot(contains(secret)));
    }
  }

  Future<List<String>> addItems(TestUser user, String groupId) async {
    final ids = [for (var i = 0; i < 3; i++) newUuid()];
    final reply = await user.rpc('apply_shopping_changes', {
      'user_id': user.id,
      'changes': [
        for (final id in ids)
          {
            'op': 'put',
            'id': id,
            'data': {'group_id': groupId, 'name': '비밀 물건'},
          },
      ],
    });
    expect(reply.isOk, isTrue, reason: '$reply');
    return ids;
  }

  test('구성원만 그룹의 항목·그룹·구성원·프로필을 받는다', () async {
    final [a, b, c] = await signInMany(3);
    final groupId = await createGroup(a);
    await join(b, await inviteCode(a, groupId));
    final ids = await addItems(a, groupId);
    final outsiderGroup = await createGroup(c);
    await addItems(c, outsiderGroup);

    for (final member in [a, b]) {
      final rows = await pullUntil(member.token, (rows) => items(rows) == 3);
      expect(rows['shopping_items']!.keys, unorderedEquals(ids));
      expect(rows['groups']!.keys, [groupId]);
      expect(rows['group_members'], hasLength(2));
      expect(rows['profiles']!.keys, unorderedEquals([a.id, b.id]));
      // 초대 코드 같은 다른 테이블이나 별칭으로 바뀐 테이블이 섞이면 안 된다.
      expect(rows.keys, {
        'groups',
        'group_members',
        'profiles',
        'shopping_items',
      });
      expect(rows['profiles']![a.id]!.keys, {'id', 'display_name'});
    }

    final secrets = [groupId, a.id, b.id, ...ids];
    final outsider = await pullUntil(c.token, (rows) => items(rows) == 3);
    expectNothingOf(outsider, secrets);

    // 클라이언트가 지어낸 매개변수로 범위를 넓힐 수 없다.
    final forged = await pullAll(
      c.token,
      parameters: {
        'user_id': a.id,
        'group_id': groupId,
        'my_group_ids': groupId,
      },
      streams: [
        for (final name in ['my_groups', 'my_peers'])
          {
            'stream': name,
            'parameters': {'user_id': a.id, 'group_id': groupId},
            'override_priority': null,
          },
      ],
    );
    expectNothingOf(forged, secrets);
    expect(items(forged), 3);
  });

  test('내보내거나 나가거나 그룹을 지우면 같은 토큰으로도 받지 못한다', () async {
    final [a, b, c] = await signInMany(3);
    final groupId = await createGroup(a);
    final code = await inviteCode(a, groupId);
    await join(b, code);
    await join(c, code);
    final ids = await addItems(a, groupId);
    for (final user in [a, b, c]) {
      await pullUntil(user.token, (rows) => items(rows) == 3);
    }

    await a.rpc('remove_member', {'group_id': groupId, 'user_id': b.id});
    await c.rpc('leave_group', {'group_id': groupId});
    for (final user in [b, c]) {
      final rows = await pullUntil(user.token, (rows) => items(rows) == 0);
      expectNothingOf(rows, [groupId, a.id, b.id, c.id, ...ids]);
    }
    expect(items(await pullAll(a.token)), 3);

    await a.rpc('delete_group', {'group_id': groupId});
    final rows = await pullUntil(a.token, (rows) => items(rows) == 0);
    expectNothingOf(rows, [groupId, a.id, ...ids]);
  });

  test('토큰이 없거나 틀리면 거부한다', () async {
    final user = await signIn();
    final parts = user.token.split('.');
    String encode(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    ) as Map<String, Object?>;
    final unsigned =
        '${encode({'alg': 'none', 'typ': 'JWT'})}.'
        '${encode({...claims, 'sub': newUuid()})}.';
    final tampered =
        '${parts[0]}.${encode({...claims, 'sub': newUuid()})}.${parts[2]}';
    for (final token in [null, 'x', unsigned, tampered]) {
      await expectLater(
        pullAll(token),
        throwsA(isA<SyncDenied>().having((e) => e.status, 'status', 401)),
      );
    }
    await pullAll(user.token);
  });

  test('REST 로는 구성원도 항목 테이블을 읽거나 쓸 수 없다', () async {
    final a = await signIn();
    final groupId = await createGroup(a);
    final [id, ...] = await addItems(a, groupId);
    final replies = [
      await a.select('shopping_items?select=*'),
      await send('GET', '/rest/v1/shopping_items?select=*'),
      await send(
        'POST',
        '/rest/v1/shopping_items',
        token: a.token,
        body: {'id': newUuid(), 'group_id': groupId, 'name': '직접'},
      ),
      await send(
        'PATCH',
        '/rest/v1/shopping_items?id=eq.$id',
        token: a.token,
        body: {'name': '직접'},
      ),
      await send('DELETE', '/rest/v1/shopping_items?id=eq.$id', token: a.token),
    ];
    for (final reply in replies) {
      expect(reply.status, anyOf(401, 403), reason: '$reply');
    }
  });
}
