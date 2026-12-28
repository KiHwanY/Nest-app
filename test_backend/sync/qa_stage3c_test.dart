import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/drift_device_list_importer.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_messages.dart';

import '../support/device.dart';

DriftDeviceListImporter _importer(Device device) => DriftDeviceListImporter(
  device.database,
  UuidV7IdGenerator(),
  const SystemClock(),
);

DriftShoppingRepository _local(Device device, [IdGenerator? ids]) =>
    DriftShoppingRepository(
      device.database,
      ids ?? UuidV7IdGenerator(),
      const SystemClock(),
    );

Future<List<String>> _localNames(Device device) async => [
  for (final item in await _local(device).watchItems().first)
    [if (item.isChecked) '✓', item.name, ?item.quantity].join(' '),
];

Future<void> _kick(Device owner, String groupId, Device member) async {
  final reply = await owner.user.rpc('remove_member', {
    'group_id': groupId,
    'user_id': member.user.id,
  });
  expect(reply.isOk, isTrue, reason: '$reply');
}

/// 거부 목록의 "'이 휴대폰' 목록에 담기" 를 모두 누른 것과 같다.
Future<int> _keepAll(Device device) async {
  final rejections = await device.engine.watchRejections().first;
  for (final rejection in rejections) {
    await _importer(device)
        .keepRejected(rejection.recordId, rejection.addedItem!);
    await device.engine.dismissRejections({rejection.recordId});
  }
  return rejections.length;
}

void main() {
  for (final isOffline in [false, true]) {
    test('시트를 연 사이 상대가 이름·수량을 고치고 이쪽은 담당자만 저장한다'
        '${isOffline ? '(이쪽이 오프라인)' : ''}', () async {
      final (a, b, groupId) = await openPair();
      final id = await a.add(groupId, '우유');
      await converge(a, b, groupId);
      final base = (await a.items(groupId)).single;

      a.isOnline = !isOffline;
      await b
          .list(groupId)
          .edit(id, ShoppingItemInput.parse(name: '저지방 우유', quantity: '2개'));
      await b.waitUntil(() async => await b.engine.pendingRecords() == 0);
      if (!isOffline) {
        await a.waitUntil(
          () async => (await a.items(groupId)).single.name == '저지방 우유',
        );
      }
      // 화면은 연 때의 이름을 그대로 보내고 담당자만 새로 고른다.
      await a
          .list(groupId)
          .edit(
            id,
            ShoppingItemInput.parse(name: base.name),
            base: base,
            assignee: (userId: b.user.id),
          );
      a.isOnline = true;
      await converge(a, b, groupId);
      final item = (await a.items(groupId)).single;
      expect(
        (item.name, item.quantity, item.assigneeId),
        ('저지방 우유', '2개', b.user.id),
      );
    });
  }

  test('담당자가 내보내지면 상대의 화면에서 비워지고, 오프라인에서 고른 지정도 비워진다', () async {
    final (a, b, groupId) = await openPair();
    final first = await a.add(groupId, '우유');
    final second = await a.add(groupId, '계란');
    await a.list(groupId).setAssignee(first, b.user.id);
    await converge(a, b, groupId);

    a.isOnline = false;
    await a.list(groupId).setAssignee(second, b.user.id);
    await _kick(a, groupId, b);
    final watch = Stopwatch()..start();
    a.isOnline = true;
    await a.waitUntil(
      () async =>
          await a.engine.pendingRecords() == 0 &&
          (await a.items(groupId)).every((item) => item.assigneeId == null) &&
          await a.count('group_members') == 1,
    );
    printOnFailure('${watch.elapsed}');
    expect(await a.engine.watchRejections().first, isEmpty);
  });

  test('오프라인에서 가져온 뒤 내보내져 모두 담아도 이 휴대폰 목록은 그대로다', () async {
    final (a, b, groupId) = await openPair();
    final device = _local(b);
    await device.add(ShoppingItemInput.parse(name: '우유', quantity: '2개'));
    await device.add(ShoppingItemInput.parse(name: '우유', quantity: '2개'));
    final checked = await device.add(ShoppingItemInput.parse(name: '계란'));
    await device.setChecked(checked, checked: true);
    await device.add(ShoppingItemInput.parse(name: '👨‍👩‍👧 간식'));
    final before = await b.rows('local_shopping_items');

    b.isOnline = false;
    expect(await _importer(b).importTo(groupId), 4);
    await _kick(a, groupId, b);
    b.isOnline = true;
    await b.waitUntil(
      () async =>
          await b.engine.pendingRecords() == 0 &&
          await b.count('shopping_items') == 0,
    );
    expect(await _keepAll(b), 4);
    expect(await b.rows('local_shopping_items'), before);
    expect(await b.engine.watchRejections().first, isEmpty);
    expect(await a.items(groupId), isEmpty);
  });

  test('가져온 뒤 그룹에서 고치거나 체크한 것을 담을 때', () async {
    final (a, b, groupId) = await openPair();
    final device = _local(b);
    await device.add(ShoppingItemInput.parse(name: '우유'));
    await device.add(ShoppingItemInput.parse(name: '계란'));
    b.isOnline = false;
    await _importer(b).importTo(groupId);
    for (final item in await b.items(groupId)) {
      if (item.name == '우유') {
        await b
            .list(groupId)
            .edit(item.id, ShoppingItemInput.parse(name: '두유'));
      } else {
        await b.list(groupId).setChecked(item.id, checked: true);
      }
    }
    await _kick(a, groupId, b);
    b.isOnline = true;
    await b.waitUntil(() async => await b.engine.pendingRecords() == 0);
    expect(await _keepAll(b), 2);
    // 이름을 고친 것만 새로 담긴다. 체크만 한 것은 원본이 남아 있어 버려진다.
    expect((await _localNames(b)).toSet(), {'우유', '계란', '두유'});
  });

  for (final total in [300, 999]) {
    test('$total개를 가져오는 시간과 순서', () async {
      final (a, b, groupId) = await openPair();
      final ids = UuidV7IdGenerator();
      final device = _local(a, ids);
      final added = <String>[];
      await a.database.transaction(() async {
        for (var i = 0; i < total; i++) {
          added.add(await device.add(ShoppingItemInput.parse(name: '물건$i')));
        }
      });
      final expected = await _localNames(a);

      final watch = Stopwatch()..start();
      expect(await _importer(a).importTo(groupId), total);
      final local = watch.elapsedMilliseconds;
      await a.waitUntil(
        () async => await a.engine.pendingRecords() == 0,
        within: const Duration(seconds: 90),
      );
      final sent = watch.elapsedMilliseconds;
      await b.waitUntil(
        () async => await b.count('shopping_items') == total,
        within: const Duration(seconds: 90),
      );
      // 결과를 보고서에 적는다.
      // ignore: avoid_print
      print(
        'QA 가져오기 $total개: 로컬 ${local}ms, 전송 끝 ${sent}ms, '
        '상대 도착 ${watch.elapsedMilliseconds}ms',
      );
      expect(await b.names(groupId), expected);
      expect(await a.engine.watchRejections().first, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 4)));
  }

  test('가져온 완료 항목의 순서', () async {
    final (a, b, groupId) = await openPair();
    final device = _local(a);
    final ids = [
      for (final name in ['가', '나', '다'])
        await device.add(ShoppingItemInput.parse(name: name)),
    ];
    // 만든 순서와 다르게 체크한다.
    for (final id in [ids[2], ids[0], ids[1]]) {
      await device.setChecked(id, checked: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final before = await _localNames(a);
    await _importer(a).importTo(groupId);
    final imported = await a.names(groupId);
    await converge(a, b, groupId);
    // 결과를 보고서에 적는다.
    // ignore: avoid_print
    print(
      'QA 완료 순서: 이 휴대폰 $before, 올리기 전 $imported, '
      '동기화 뒤 ${await b.names(groupId)}',
    );
    expect(imported, before);
  });
}
