import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/sync_connection.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/sync/sync_engine.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/sync_probe.dart';

/// 같은 휴대폰에서 계정이 바뀌어도 앞사람의 데이터와 보내지 못한 변경이 뒷사람에게
/// 넘어가지 않는지 확인한다.
void main() {
  late Device device;
  late TestUser first;
  late String groupId;

  /// 첫 계정이 오프라인에서 두 개를 쓴 상태로 만든다.
  setUp(() async {
    device = await Device.open();
    await device.database.customStatement(
      'INSERT INTO local_shopping_items (id, name, updated_at) '
      "VALUES ('1', '내 것', '2026-01-01T00:00:00.000Z')",
    );
    await device.signIn('엄마');
    first = device.user;
    groupId = await createGroup(first);
    await device.waitForGroup(groupId);
    await device.add(groupId, '올라간 것');
    await device.waitUntil(
      () async => await device.engine.pendingRecords() == 0,
    );
    device.isOnline = false;
    await device.add(groupId, '비밀 하나');
    await device.add(groupId, '비밀 둘');
  });

  Future<void> expectCleanFor(String name) async {
    device.isOnline = true;
    await device.signIn(name);
    final second = device.user;
    final own = await createGroup(second);
    await device.waitForGroup(own);
    await device.add(own, '새 항목');
    await device.waitUntil(
      () async => await device.engine.pendingRecords() == 0,
    );
    expect((await device.rows('groups')).map((row) => row['id']), [own]);
    expect((await device.rows('profiles')).map((row) => row['id']), [
      second.id,
    ]);
    expect((await device.rows('shopping_items')).map((row) => row['name']), [
      '새 항목',
    ]);
    expect(await device.engine.watchRejections().first, isEmpty);
    // 첫 계정의 그룹에도 아무 일이 없었다.
    final server = (await pullUntil(
      first.token,
      (rows) => rows['shopping_items'] != null,
    ))['shopping_items']!;
    expect(server.values.map((row) => row['name']), ['올라간 것']);
    expect(await device.rows('local_shopping_items'), hasLength(1));
  }

  test('버리고 로그아웃한 뒤 다른 계정', () async {
    expect(
      await device.engine.endSession(unsent: UnsentPolicy.discard),
      isTrue,
    );
    expect(await device.count('shopping_items'), 0);
    await expectCleanFor('아빠');
  });

  test('비우기 전에 앱이 꺼진 뒤 다른 계정', () async {
    await device.restart();
    expect(await device.engine.pendingRecords(), 2);
    await expectCleanFor('아빠');
  });

  test('세션이 끊겨 보관하던 중에 다른 계정', () async {
    expect(await device.engine.endSession(unsent: UnsentPolicy.hide), isFalse);
    await expectCleanFor('아빠');
  });

  test('앱의 연결 코드로 세션이 끊겨도 보던 목록이 다른 그룹으로 바뀌지 않는다', () async {
    final auth = SupabaseAuthRepository(device.client, device.database);
    final connection = SyncConnection(
      device.client,
      device.engine,
      device.backend.endpoint,
    );
    addTearDown(auth.dispose);
    addTearDown(connection.dispose);
    final directory = DriftListDirectory(device.database);
    await directory.select(const DeviceList());
    final seen = <ShoppingListRef>[];
    final subscription = directory.watch().listen((l) => seen.add(l.current));
    addTearDown(subscription.cancel);

    await device.client.auth.signOut().catchError(
      (Object _) {},
      test: (_) => true,
    );
    await device.waitUntil(
      () async => await device.count('cache_current_list') == 0,
    );
    final kept = await device.engine.watchState().first;
    expect((kept.isSuspended, kept.pendingRecords), (true, 2));
    expect(seen.toSet(), {const DeviceList()});
  });

  test('세션이 끊겼다가 같은 계정으로 돌아오면 이어서 보낸다', () async {
    expect(await device.engine.endSession(unsent: UnsentPolicy.hide), isFalse);
    await device.restart();
    final kept = await device.engine.watchState().first;
    expect((kept.phase, kept.isSuspended), (SyncPhase.off, true));
    expect(kept.pendingRecords, 2);

    device.isOnline = true;
    await device.connect();
    await device.waitUntil(
      () async => await device.engine.pendingRecords() == 0,
    );
    final server = (await pullUntil(
      first.token,
      (rows) => rows['shopping_items']?.length == 3,
    ))['shopping_items']!;
    expect(
      server.values.map((row) => row['name']),
      unorderedEquals(['올라간 것', '비밀 하나', '비밀 둘']),
    );
    expect(await device.rows('local_shopping_items'), hasLength(1));
  });
}
