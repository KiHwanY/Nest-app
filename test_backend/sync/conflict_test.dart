import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

import '../../test/support/fake_clock.dart';
import '../support/device.dart';
import '../support/sync_probe.dart';

/// 충돌 규칙(docs/stages/stage-3.md 결정 5)을 기기 두 대로 확인한다. 같은 상황을
/// A 가 먼저 연결할 때와 B 가 먼저 연결할 때 모두 실행한다.
void main() {
  /// 두 기기가 같은 항목 '우유' 를 가진 채 끊긴 뒤 각자 바꾸고 차례로 연결한다.
  /// [expectItem] 은 마지막에 남은 항목을 더 확인한다.
  Future<List<String>> resolve(
    (Device, Device, String) pair, {
    required Future<void> Function(Device device, String id) a,
    required Future<void> Function(Device device, String id) b,
    required bool isAFirst,
    Future<void> Function(Device device, String id)? before,
    void Function(ShoppingItem item)? expectItem,
  }) async {
    final (deviceA, deviceB, groupId) = pair;
    final id = await deviceA.add(groupId, '우유');
    await before?.call(deviceA, id);
    await converge(deviceA, deviceB, groupId);

    deviceA.isOnline = false;
    deviceB.isOnline = false;
    await a(deviceA, id);
    await b(deviceB, id);
    for (final device in isAFirst ? [deviceA, deviceB] : [deviceB, deviceA]) {
      device.isOnline = true;
      await device.waitUntil(
        () async => await device.engine.pendingRecords() == 0,
      );
    }
    await converge(deviceA, deviceB, groupId);

    final result = await deviceA.names(groupId);
    expect(await deviceB.names(groupId), result);
    for (final device in [deviceA, deviceB]) {
      expect(await device.engine.watchRejections().first, isEmpty);
    }
    expectItem?.call((await deviceB.items(groupId)).single);
    // 다음 상황을 위해 비운다.
    await deviceA.list(groupId).softDelete({id});
    await converge(deviceA, deviceB, groupId);
    return result;
  }

  Future<void> Function(Device, String) rename(
    String groupId,
    String name, [
    String? quantity,
  ]) =>
      (device, id) => device
          .list(groupId)
          .edit(id, ShoppingItemInput.parse(name: name, quantity: quantity));
  Future<void> Function(Device, String) check(
    String groupId, {
    bool checked = true,
  }) =>
      (device, id) => device.list(groupId).setChecked(id, checked: checked);
  Future<void> Function(Device, String) delete(String groupId) =>
      (device, id) => device.list(groupId).softDelete({id});

  test('표의 규칙대로 풀리고 두 기기가 같아진다', () async {
    final pair = await openPair();
    final (deviceA, deviceB, g) = pair;
    for (final isAFirst in [true, false]) {
      String last(String fromA, String fromB) => isAFirst ? fromB : fromA;

      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          a: check(g),
          b: rename(g, '우유', '2개'),
        ),
        ['✓ 우유 2개'],
        reason: '서로 다른 필드는 둘 다 반영',
      );
      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          a: rename(g, '두유'),
          b: rename(g, '저지방 우유'),
        ),
        [last('두유', '저지방 우유')],
        reason: '이름은 나중에 닿은 값',
      );
      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          a: rename(g, '우유', '2개'),
          b: rename(g, '우유', '3개'),
        ),
        ['우유 ${last('2개', '3개')}'],
        reason: '수량은 나중에 닿은 값',
      );
      expect(
        await resolve(pair, isAFirst: isAFirst, a: check(g), b: check(g)),
        ['✓ 우유'],
        reason: '둘 다 체크',
      );
      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          a: delete(g),
          b: rename(g, '두유', '2개'),
        ),
        isEmpty,
        reason: '삭제가 수정을 이긴다',
      );
      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          before: check(g),
          // 완료로 알고 지웠지만 B 는 다시 필요하다고 했다.
          a: delete(g),
          b: check(g, checked: false),
        ),
        // B 의 해제가 먼저 닿아야 남는다. 삭제가 먼저면 해제는 무시된다.
        isAFirst ? isEmpty : ['우유'],
        reason: '완료 삭제 대 체크 해제',
      );
      expect(
        await resolve(
          pair,
          isAFirst: isAFirst,
          a: (device, id) => device.list(g).setAssignee(id, deviceA.user.id),
          b: (device, id) => device.list(g).setAssignee(id, deviceB.user.id),
          expectItem: (item) =>
              expect(item.assigneeId, last(deviceA.user.id, deviceB.user.id)),
        ),
        ['우유'],
      );
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('동시에 추가한 같은 이름은 둘 다 남고 순서가 같다', () async {
    final (a, b, groupId) = await openPair();
    a.isOnline = false;
    b.isOnline = false;
    await a.add(groupId, '우유');
    await b.add(groupId, '우유');
    a.isOnline = true;
    b.isOnline = true;
    await converge(a, b, groupId);

    final items = await a.items(groupId);
    expect(items.map((item) => item.name), ['우유', '우유']);
    expect(await b.items(groupId), items);
  });

  test('실행 취소는 되살리고, 늦게 온 수정은 되살리지 못한다', () async {
    final (a, b, groupId) = await openPair();
    final id = await a.add(groupId, '우유');
    await converge(a, b, groupId);

    b.isOnline = false;
    await b.list(groupId).edit(id, ShoppingItemInput.parse(name: '두유'));
    await a.list(groupId).softDelete({id});
    await a.waitUntil(() async => await a.engine.pendingRecords() == 0);
    b.isOnline = true;
    await converge(a, b, groupId);
    expect(await b.names(groupId), isEmpty);

    await a.list(groupId).restore({id});
    await converge(a, b, groupId);
    expect(await b.names(groupId), ['우유']);
  });

  test('나간 사람을 담당자로 정하면 비워진다', () async {
    final (a, b, groupId) = await openPair();
    final id = await a.add(groupId, '우유');
    await a.list(groupId).setAssignee(id, b.user.id);
    await converge(a, b, groupId);
    expect((await b.items(groupId)).single.assigneeId, b.user.id);

    a.isOnline = false;
    await b.user.rpc('leave_group', {'group_id': groupId});
    final other = await a.add(groupId, '달걀');
    await a.list(groupId).setAssignee(other, b.user.id);
    a.isOnline = true;
    await a.waitUntil(
      () async =>
          await a.engine.pendingRecords() == 0 &&
          (await a.items(groupId)).every((item) => item.assigneeId == null),
    );
    expect(await a.names(groupId), ['달걀', '우유']);
  });

  test('시계가 2년씩 틀려도 도착 순서만 따르고 시각은 서버가 정한다', () async {
    final now = DateTime.timestamp();
    final (a, b, groupId) = await openPair(
      clockA: FakeClock(now.add(const Duration(days: 730))),
      clockB: FakeClock(now.subtract(const Duration(days: 730))),
    );
    final id = await a.add(groupId, '우유');
    await converge(a, b, groupId);

    await a.list(groupId).edit(id, ShoppingItemInput.parse(name: '미래'));
    await converge(a, b, groupId);
    await b.list(groupId).edit(id, ShoppingItemInput.parse(name: '과거'));
    await b.list(groupId).setChecked(id, checked: true);
    await converge(a, b, groupId);

    expect(await a.names(groupId), ['✓ 과거']);
    final row = (await pullAll(a.user.token))['shopping_items']![id]!;
    for (final column in ['updated_at', 'checked_at']) {
      final time = DateTime.parse(row[column]! as String);
      expect(time.isUtc, isTrue);
      expect(
        time.difference(DateTime.timestamp()).abs(),
        lessThan(const Duration(seconds: 5)),
      );
    }
  });

  test('서버가 처리한 뒤 응답을 잃어도 결과가 한 번만 반영된다', () async {
    final (a, b, groupId) = await openPair();
    a.http.repliesToLose = 1;
    final id = await a.add(groupId, '우유');
    await a.waitUntil(() async => a.http.repliesToLose == 0);
    await a.waitUntil(() async => await a.engine.pendingRecords() == 0);
    a.http.repliesToLose = 1;
    await a.list(groupId).edit(id, ShoppingItemInput.parse(name: '두유'));
    await a.waitUntil(() async => a.http.repliesToLose == 0);
    await converge(a, b, groupId);

    expect(await b.names(groupId), ['두유']);
    expect(await a.engine.watchRejections().first, isEmpty);
  });
}
