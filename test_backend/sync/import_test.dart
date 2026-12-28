import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/drift_device_list_importer.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/sync/sync_engine.dart';

import '../support/backend.dart';
import '../support/device.dart';

void main() {
  DriftDeviceListImporter importer(Device device) => DriftDeviceListImporter(
    device.database,
    UuidV7IdGenerator(),
    const SystemClock(),
  );

  Future<void> fill(Device device) async {
    final list = DriftShoppingRepository(
      device.database,
      UuidV7IdGenerator(),
      const SystemClock(),
    );
    for (final name in ['우유', '계란', '쌀']) {
      await list.add(ShoppingItemInput.parse(name: name));
    }
  }

  Future<Set<Object?>> ids(Device device) async => {
    for (final row in await device.rows('shopping_items')) row['id'],
  };

  test('가져온 항목이 구성원에게 닿고, 비운 뒤 다시 가져와도 겹치지 않는다', () async {
    final (a, b, groupId) = await openPair();
    await fill(a);
    a.isOnline = false;
    expect(await importer(a).importTo(groupId), 3);
    final first = await ids(a);
    await a.engine.endSession(unsent: UnsentPolicy.discard);
    expect(await ids(a), isEmpty);

    a.isOnline = true;
    await a.connect();
    await a.waitForGroup(groupId);
    expect(await importer(a).importTo(groupId), 3);
    expect(await ids(a), first);
    await converge(a, b, groupId);
    expect(await b.names(groupId), ['쌀', '계란', '우유']);

    // 이미 올라간 뒤에 비워도 서버에서 받은 것이 있으므로 더하지 않는다.
    await a.engine.endSession(unsent: UnsentPolicy.discard);
    await a.connect();
    await a.waitUntil(() async => (await ids(a)).length == 3);
    expect(await importer(a).importTo(groupId), 0);
    expect(await a.count('local_shopping_items'), 3);
  });

  test('같은 휴대폰에서 다른 구성원이 가져와도 같은 id 로 한 번만 들어간다', () async {
    final (a, b, groupId) = await openPair();
    await fill(a);
    final code = await inviteCode(a.user, groupId);
    a.isOnline = false;
    await importer(a).importTo(groupId);
    final first = await ids(a);
    await a.engine.endSession(unsent: UnsentPolicy.discard);

    a.isOnline = true;
    await a.signIn('이모');
    expect(await join(a.user, code), 'joined');
    await a.waitForGroup(groupId);
    expect(await importer(a).importTo(groupId), 3);
    expect(await ids(a), first);
    await converge(a, b, groupId);
    expect(await b.names(groupId), hasLength(3));
  });

  test('한도에 걸린 것은 담아도 늘지 않고, 자리가 나면 다시 가져온다', () async {
    final a = await Device.open();
    await a.signIn('엄마');
    final groupId = await createGroup(a.user);
    await a.waitForGroup(groupId);
    await fill(a);
    Future<void> apply(List<Map<String, Object?>> changes) async {
      final reply = await a.user.rpc('apply_shopping_changes', {
        'user_id': a.user.id,
        'changes': changes,
      });
      expect(reply.isOk, isTrue, reason: '$reply');
    }

    final fillers = [for (var i = 0; i < 999; i++) newUuid()];
    for (var i = 0; i < fillers.length; i += 100) {
      await apply([
        for (final id in fillers.skip(i).take(100))
          {
            'op': 'put',
            'id': id,
            'data': {'group_id': groupId, 'name': '채우기'},
          },
      ]);
    }
    await a.waitUntil(() async => await a.count('shopping_items') == 999);
    expect(await importer(a).importTo(groupId), 3);
    await a.waitUntil(() async => await a.engine.pendingRecords() == 0);
    final rejections = await a.engine.watchRejections().first;
    expect(rejections.map((r) => r.reason), ['limit_reached', 'limit_reached']);
    await a.waitUntil(() async => await a.count('shopping_items') == 1000);

    final device = importer(a);
    await device.keepRejected(
      rejections.first.recordId,
      ShoppingItemInput.parse(name: rejections.first.data['name']! as String),
    );
    expect(await a.count('local_shopping_items'), 3);

    await a.list(groupId).softDelete(fillers.take(10).toSet());
    await a.waitUntil(() async => await a.engine.pendingRecords() == 0);
    expect(await device.importTo(groupId), 2);
    await a.waitUntil(() async => await a.engine.pendingRecords() == 0);
    expect(await a.engine.watchRejections().first, isEmpty);
    expect(await device.importTo(groupId), 0);
  });

  test('담당자가 상대에게 보이고, 구성원이 아닌 사람은 비워진다', () async {
    final (a, b, groupId) = await openPair();
    final id = await a.add(groupId, '우유');
    await a.list(groupId).setAssignee(id, b.user.id);
    await converge(a, b, groupId);
    expect((await b.items(groupId)).single.assigneeId, b.user.id);

    final outsider = await signIn(name: '남');
    await b.list(groupId).setAssignee(id, outsider.id);
    await converge(a, b, groupId);
    expect((await a.items(groupId)).single.assigneeId, isNull);
  });
}
