import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/sync_connection.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/sync_probe.dart';

/// 앱이 쓰는 인증 저장소, 연결 코드, 목록 고르기, 그룹 장보기를 함께 써서 확인한다.
final class _Phone {
  new(this.device, this.auth, this.directory);

  static Future<_Phone> open(String name) async {
    final device = await Device.open();
    await device.database.customStatement(
      'INSERT INTO local_shopping_items (id, name, updated_at) '
      "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
    );
    await device.signIn(name);
    final auth = SupabaseAuthRepository(device.client, device.database);
    final connection = SyncConnection(
      device.client,
      device.engine,
      device.backend.endpoint,
    );
    addTearDown(auth.dispose);
    addTearDown(connection.dispose);
    final phone = _Phone(device, auth, DriftListDirectory(device.database));
    final subscription = phone.directory.watch().listen(phone.seen.add);
    addTearDown(subscription.cancel);
    return phone;
  }

  final Device device;
  final SupabaseAuthRepository auth;
  final DriftListDirectory directory;
  final List<ShoppingLists> seen = [];

  Future<ShoppingLists> get lists => directory.watch().first;

  Iterable<ShoppingListRef> get shown => seen.map((lists) => lists.current);

  Future<void> showing(ShoppingListRef list) =>
      device.waitUntil(() async => (await lists).current == list);

  Future<void> sent() =>
      device.waitUntil(() async => await device.engine.pendingRecords() == 0);

  Future<String> signInAs(String name) async {
    final email = newEmail();
    await auth.sendCode(EmailAddress.tryParse(email)!);
    await auth.verifyCode(
      EmailAddress.tryParse(email)!,
      (await readMail(email)).code,
    );
    await auth.saveDisplayName(DisplayName.tryParse(name)!);
    return device.client.auth.currentUser!.id;
  }

  /// 기기의 모든 표에서 [needle] 이 들어 있는 곳.
  Future<List<String>> tablesContaining(String needle) async {
    final tables = await device.database
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    return [
      for (final table in tables)
        if ((await device.rows('"${table.data['name']}"'))
            .toString()
            .contains(needle))
          table.data['name']! as String,
    ];
  }
}

/// [member] 를 [owner] 의 새 그룹에 참여시킨다.
Future<String> _invite(TestUser owner, _Phone member) async {
  final groupId = await createGroup(owner);
  await join(member.device.user, await inviteCode(owner, groupId));
  await member.device.waitForGroup(groupId);
  return groupId;
}

Future<void> _kick(TestUser owner, String groupId, String userId) async {
  final reply = await owner.rpc('remove_member', {
    'group_id': groupId,
    'user_id': userId,
  });
  expect(reply.isOk, isTrue, reason: '$reply');
}

void main() {
  late TestUser owner;

  setUp(() async => owner = await signIn(name: '주인'));

  for (final isOffline in [false, true]) {
    test('보던 그룹에서 ${isOffline ? '오프라인 중에' : '온라인 중에'} 내보내지면 '
        '다른 그룹이 아니라 이 휴대폰 목록이 된다', () async {
      final phone = await _Phone.open('아빠');
      final first = await _invite(owner, phone);
      final second = await _invite(owner, phone);
      // 직접 고르지 않고 자동으로 고른 그룹을 본다.
      await phone.showing(GroupList(first));
      final list = phone.device.list(first);

      phone.device.isOnline = !isOffline;
      if (isOffline) {
        await list.add(ShoppingItemInput.parse(name: '오프라인 우유'));
      }
      await _kick(owner, first, phone.device.user.id);
      phone.device.isOnline = true;
      await phone.showing(const DeviceList());
      await phone.sent();

      expect((await phone.lists).isLost, isTrue);
      expect(phone.shown, isNot(contains(GroupList(second))));
      await expectLater(
        list.add(ShoppingItemInput.parse(name: '늦은 추가')),
        throwsA(isA<ShoppingListGoneException>()),
      );
      expect(await phone.device.engine.pendingRecords(), 0);
      expect(await phone.device.count('local_shopping_items'), 1);
      final rejections = await phone.device.engine.watchRejections().first;
      expect(rejections.map((r) => r.data['name']), [if (isOffline) '오프라인 우유']);
      final server = await pullAll(owner.token);
      expect(server['shopping_items'] ?? const {}, isEmpty);
    });
  }

  test('오프라인 로그아웃은 취소하면 그대로이고, 버리면 올라가지 않는다', () async {
    final phone = await _Phone.open('아빠');
    final groupId = await _invite(owner, phone);
    await phone.showing(GroupList(groupId));
    final list = phone.device.list(groupId);
    phone.device.isOnline = false;
    for (final name in ['비밀 하나', '비밀 둘', '비밀 셋']) {
      await list.add(ShoppingItemInput.parse(name: name));
    }

    final watch = Stopwatch()..start();
    expect(await phone.auth.signOut(), 3);
    expect(watch.elapsed, greaterThan(const Duration(seconds: 5)));
    expect(phone.device.client.auth.currentUser, isNotNull);
    expect((await phone.lists).current, GroupList(groupId));
    // 취소한 뒤에도 계속 쓸 수 있다.
    await list.add(ShoppingItemInput.parse(name: '비밀 넷'));
    expect(await phone.device.engine.pendingRecords(), 4);

    expect(await phone.auth.signOut(discardPending: true), 0);
    expect(phone.device.client.auth.currentUser, isNull);
    await phone.device.waitUntil(
      () async => await phone.device.count('cache_current_list') == 0,
    );
    expect((await phone.lists).current, const DeviceList());
    expect((await phone.lists).isLost, isFalse);
    expect(await phone.device.engine.pendingRecords(), 0);
    expect(await phone.tablesContaining('비밀'), isEmpty);

    phone.device.isOnline = true;
    final second = await phone.signInAs('삼촌');
    await phone.device.waitUntil(
      () async => (await phone.device.engine.watchState().first).hasSynced,
    );
    for (final table in ['groups', 'group_members', 'shopping_items']) {
      expect(await phone.device.rows(table), isEmpty, reason: table);
    }
    expect((await phone.lists).current, const DeviceList());
    final kept = await phone.device.rows('sync_owner');
    expect(kept.single['account_id'], second);
    final server = await pullAll(owner.token);
    expect(server['shopping_items'] ?? const {}, isEmpty);
    expect(await phone.device.count('local_shopping_items'), 1);
  });

  test('로그아웃을 누른 뒤 5초 안에 연결되면 묻지 않고 보내고 나간다', () async {
    final phone = await _Phone.open('아빠');
    final groupId = await _invite(owner, phone);
    await phone.showing(GroupList(groupId));
    phone.device.isOnline = false;
    await phone.device.add(groupId, '막판 우유');
    Timer(const Duration(seconds: 1), () => phone.device.isOnline = true);

    expect(await phone.auth.signOut(), 0);
    expect(phone.device.client.auth.currentUser, isNull);
    final server = (await pullUntil(
      owner.token,
      (rows) => rows['shopping_items']?.length == 1,
    ))['shopping_items']!;
    expect(server.values.single['name'], '막판 우유');
    expect(await phone.device.count('shopping_items'), 0);
  });

  for (final isRejected in [false, true]) {
    test('${isRejected ? '세션이 끊긴' : '로그아웃한'} 뒤 다른 계정에는 '
        '앞 계정의 것이 없다', () async {
      final phone = await _Phone.open('아빠');
      final groupId = await _invite(owner, phone);
      await phone.showing(GroupList(groupId));
      final firstId = phone.device.user.id;
      await phone.device.add(groupId, '비밀 올라간 것');
      await phone.sent();

      if (isRejected) {
        phone.device.isOnline = false;
        await phone.device.add(groupId, '비밀 못 보낸 것');
        await phone.device.client.auth.signOut().catchError(
          (Object _) {},
          test: (_) => true,
        );
        await phone.device.waitUntil(
          () async => await phone.device.count('cache_current_list') == 0,
        );
        expect(await phone.device.engine.pendingRecords(), 1);
        expect((await phone.lists).current, const DeviceList());
        phone.device.isOnline = true;
      } else {
        expect(await phone.auth.signOut(), 0);
      }

      await phone.signInAs('삼촌');
      await phone.device.waitUntil(
        () async => (await phone.device.engine.watchState().first).hasSynced,
      );
      expect(await phone.device.engine.pendingRecords(), 0);
      expect(await phone.tablesContaining('비밀'), isEmpty);
      expect(await phone.tablesContaining(firstId), isEmpty);
      expect(await phone.tablesContaining(groupId), isEmpty);
      expect((await phone.lists).current, const DeviceList());
      expect((await phone.lists).groups, isEmpty);
      final server = (await pullUntil(
        owner.token,
        (rows) => rows['shopping_items'] != null,
      ))['shopping_items']!;
      expect(server.values.map((row) => row['name']), ['비밀 올라간 것']);
      expect(await phone.device.count('local_shopping_items'), 1);
    });
  }
}
