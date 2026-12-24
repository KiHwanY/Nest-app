import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/shopping/data/drift_group_shopping_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';
import 'package:nest/sync/sync_engine.dart';

import '../../../support/fake_clock.dart';
import '../../../support/test_database.dart';

void main() {
  late AppDatabase database;
  late DriftGroupShoppingRepository home;
  late DriftGroupShoppingRepository office;
  final milk = ShoppingItemInput.parse(name: '우유', quantity: '2개');

  DriftGroupShoppingRepository list(String groupId) =>
      DriftGroupShoppingRepository(
        database,
        UuidV7IdGenerator(),
        FakeClock(),
        groupId: groupId,
      );

  setUp(() async {
    database = await openTestDatabase(createTemporaryDatabasePath());
    addTearDown(database.close);
    for (final id in ['home', 'office']) {
      await database.customStatement(
        "INSERT INTO groups (id, name) VALUES ('$id', '$id')",
      );
    }
    home = list('home');
    office = list('office');
  });

  /// 업로드 큐에 쌓인 장보기 변경.
  Future<List<Map<String, Object?>>> queue() async => [
    for (final row
        in await database.customSelect('SELECT data FROM ps_crud').get())
      if (jsonDecode(row.read<String>('data'))
          case {'type': 'shopping_items'} && final Map<String, Object?> change)
        change,
  ];

  test('고치는 사이 다른 사람이 바꾼 값은 덮지 않는다', () async {
    final id = await home.add(milk);
    final seen = (await home.watchItems().first).single;
    await home.edit(
      id,
      ShoppingItemInput.parse(name: '저지방 우유', quantity: '3개'),
    );
    Future<(String, String?, String?)> now() async {
      final item = (await home.watchItems().first).single;
      return (item.name, item.quantity, item.assigneeId);
    }

    await home.edit(id, milk, base: seen, assignee: (userId: 'b'));
    expect(await now(), ('저지방 우유', '3개', 'b'));
    await home.edit(id, ShoppingItemInput.parse(name: '우유'), base: seen);
    expect(await now(), ('저지방 우유', null, 'b'));
    await home.edit(id, milk, base: seen, assignee: (userId: null));
    expect(await now(), ('저지방 우유', null, null));

    final writes = (await queue()).length;
    await home.edit(id, milk, base: seen);
    expect(await queue(), hasLength(writes));
  });

  test('목록끼리 섞이지 않고 다른 목록의 항목은 고칠 수 없다', () async {
    final device = DriftShoppingRepository(
      database,
      UuidV7IdGenerator(),
      FakeClock(),
    );
    final id = await home.add(milk);
    await device.add(ShoppingItemInput.parse(name: '내 것'));

    expect((await home.watchItems().first).single.id, id);
    expect(await office.watchItems().first, isEmpty);
    expect((await device.watchItems().first).single.name, '내 것');

    for (final other in <ShoppingRepository>[office, device]) {
      await expectLater(
        other.setChecked(id, checked: true),
        throwsA(isA<ShoppingItemNotFoundException>()),
      );
      await other.softDelete({id});
    }
    expect(await home.watchItems().first, hasLength(1));
    // 이 휴대폰 목록의 변경은 업로드 큐에 쌓이지 않는다.
    expect(await queue(), hasLength(1));
  });

  test('바뀐 필드만, 완료 여부와 함께 큐에 쌓인다', () async {
    final id = await home.add(milk);
    await home.setChecked(id, checked: true);
    await home.edit(id, ShoppingItemInput.parse(name: '두유', quantity: '2개'));
    await home.setAssignee(id, 'mom');
    await home.softDelete({id});
    await home.restore({id});

    final changes = await queue();
    expect(changes.map((change) => change['op']), [
      'PUT',
      ...List.filled(5, 'PATCH'),
    ]);
    expect(changes.first['data'], containsPair('group_id', 'home'));
    // 시계를 멈춰 두었으므로 updated_at 은 첫 저장과 같아 빠진다.
    expect(
      [for (final change in changes.skip(1)) (change['data']! as Map).keys],
      [
        ['checked_at'],
        ['name'],
        ['assignee_id'],
        ['deleted_at'],
        ['deleted_at'],
      ],
    );
    expect((changes[4]['old']! as Map)['checked_at'], isNotNull);
    expect((changes[5]['data']! as Map)['deleted_at'], isNull);
  });

  test('바뀐 값이 없으면 큐에 쌓지 않는다', () async {
    final id = await home.add(milk);
    await home.edit(id, milk);
    await home.setChecked(id, checked: false);
    await home.setAssignee(id, null);
    await home.restore({id});
    expect(await queue(), hasLength(1));
  });

  test('그룹이 사라지면 어떤 쓰기도 저장하지 않는다', () async {
    final id = await home.add(milk);
    await database.customStatement("DELETE FROM groups WHERE id = 'home'");

    final writes = <Future<void> Function()>[
      () => home.add(milk),
      () => home.edit(id, ShoppingItemInput.parse(name: '두유')),
      () => home.setChecked(id, checked: true),
      () => home.setAssignee(id, 'mom'),
      () => home.softDelete({id}),
      () => home.restore({id}),
    ];
    for (final write in writes) {
      await expectLater(write(), throwsA(isA<ShoppingListGoneException>()));
    }
    expect(await queue(), hasLength(1));
  });

  test('세션을 끝내느라 숨긴 뒤에는 쓰지 못한다', () async {
    await home.add(milk);
    await database.customStatement(
      'INSERT INTO sync_owner (id, account_id, is_suspended) '
      "VALUES ('owner', 'mom', 1)",
    );
    await expectLater(
      home.add(milk),
      throwsA(isA<ShoppingListGoneException>()),
    );
    expect(await queue(), hasLength(1));
  });

  test('동기화 데이터를 비우면 보고 있던 목록도 바로 비워진다', () async {
    await home.add(milk);
    final lengths = expectLater(
      home.watchItems().map((items) => items.length),
      emitsInOrder([1, emitsThrough(0)]),
    );
    await pumpEventQueue();
    await database.sync.endSession(unsent: UnsentPolicy.discard);
    await lengths.timeout(const Duration(seconds: 5));
  });
}
