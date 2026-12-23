import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

import '../../../support/fake_clock.dart';
import '../../../support/test_database.dart';

void main() {
  late String path;
  late FakeClock clock;
  late AppDatabase database;
  late DriftShoppingRepository repository;

  Future<void> open() async {
    database = await openTestDatabase(path);
    repository = DriftShoppingRepository(database, UuidV7IdGenerator(), clock);
  }

  setUp(() async {
    path = createTemporaryDatabasePath();
    clock = FakeClock();
    await open();
  });
  tearDown(() => database.close());

  Future<String> add(String name, [String? quantity]) =>
      repository.add(ShoppingItemInput.parse(name: name, quantity: quantity));
  Future<List<ShoppingItem>> items() => repository.watchItems().first;
  Future<List<String>> names() async => [
    for (final item in await items()) item.name,
  ];
  Future<ShoppingItemRow> row(String id) => (database.select(
    database.localShoppingItems,
  )..where((t) => t.id.equals(id))).getSingle();

  /// 저장된 값 그대로. 하나라도 다시 썼는지 비교할 때 쓴다.
  Future<Map<String, Object?>> stored(String id) async =>
      (await database
              .customSelect(
                'SELECT * FROM local_shopping_items WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .data;

  test('쓰기 결과가 구독 중인 스트림에 반영된다', () async {
    final events = <List<ShoppingItem>>[];
    final errors = <Object>[];
    final subscription = repository.watchItems().listen(
      events.add,
      onError: errors.add,
    );

    final milk = await add('우유', '2개');
    final egg = await add('계란');
    final tofu = await add('두부');
    await repository.edit(
      milk,
      ShoppingItemInput.parse(name: '저지방 우유', quantity: '1개'),
    );
    await repository.setChecked(egg, checked: true);
    await repository.softDelete({tofu});

    final expected = [
      ShoppingItem(
        id: milk,
        name: '저지방 우유',
        quantity: '1개',
        updatedAt: clock.now,
      ),
      ShoppingItem(
        id: egg,
        name: '계란',
        checkedAt: clock.now,
        updatedAt: clock.now,
      ),
    ];
    await _until(() => events.isNotEmpty && _same(events.last, expected));
    expect(events.last, expected);
    expect(errors, isEmpty);
    await subscription.cancel();
  });

  test('닫고 같은 파일을 다시 열어도 그대로 남는다', () async {
    await add('우유', '2개');
    await add('계란');
    final tofu = await add('두부');
    final onion = await add('양파');
    await repository.setChecked(tofu, checked: true);
    await repository.softDelete({onion});
    final before = await items();

    await database.close();
    await open();

    expect(before, hasLength(3));
    expect(await items(), before);
  });

  test('삭제는 행을 남기고, 복원하면 체크 상태까지 돌아온다', () async {
    final id = await add('우유');
    await repository.setChecked(id, checked: true);
    clock.advance();

    await repository.softDelete({id});

    expect(await items(), isEmpty);
    expect((await row(id)).deletedAt, clock.now);

    await repository.restore({id});

    expect((await items()).single.isChecked, isTrue);
    expect((await row(id)).deletedAt, isNull);
  });

  test('updatedAt 은 값이 바뀔 때만 현재 시각이 된다', () async {
    final id = await add('우유');
    expect((await row(id)).updatedAt, clock.now);

    final changes = <Future<void> Function()>[
      () => repository.edit(id, ShoppingItemInput.parse(name: '두유')),
      () => repository.setChecked(id, checked: true),
      () => repository.softDelete({id}),
      () => repository.restore({id}),
    ];
    for (final change in changes) {
      clock.advance();
      await change();
      final updatedAt = (await row(id)).updatedAt;
      expect(updatedAt, clock.now);
      expect(updatedAt.isUtc, isTrue);
    }

    final last = await stored(id);
    clock.advance();
    await repository.edit(id, ShoppingItemInput.parse(name: '두유'));
    await repository.setChecked(id, checked: true);
    await repository.restore({id});
    expect(await stored(id), last);

    await repository.softDelete({id});
    final deleted = await stored(id);
    clock.advance();
    await repository.softDelete({id});
    expect(await stored(id), deleted);
  });

  test('없거나 삭제된 항목은 수정하거나 체크할 수 없다', () async {
    final deleted = await add('우유');
    await repository.softDelete({deleted});
    final input = ShoppingItemInput.parse(name: '두유');
    final notFound = throwsA(isA<ShoppingItemNotFoundException>());

    for (final id in ['missing', deleted]) {
      await expectLater(repository.edit(id, input), notFound);
      await expectLater(repository.setChecked(id, checked: true), notFound);
    }

    final rows = await database.select(database.localShoppingItems).get();
    expect(rows.single.name, '우유');
  });

  test('필수값이 빠진 행이 있어도 나머지 목록을 보여준다', () async {
    await add('우유');
    await add('계란');
    await database.customStatement(
      "INSERT INTO local_shopping_items (id) VALUES ('broken')",
    );

    expect(await names(), ['계란', '우유']);
  });

  test('미완료는 최근 추가 순, 완료는 최근 완료 순으로 정렬한다', () async {
    final a = await add('A');
    final b = await add('B');
    await add('C');
    await repository.setChecked(a, checked: true);
    clock.advance();
    await repository.setChecked(b, checked: true);

    expect(await names(), ['C', 'B', 'A']);
  });

  test('로컬 전용이므로 업로드 큐가 비어 있다', () async {
    for (var i = 0; i < 4; i++) {
      final id = await add('항목 $i');
      await repository.setChecked(id, checked: true);
      await repository.softDelete({id});
    }

    final result = await database
        .customSelect('SELECT count(*) AS count FROM ps_crud')
        .getSingle();
    expect(result.read<int>('count'), 0);
  });
}

bool _same(List<ShoppingItem> a, List<ShoppingItem> b) =>
    a.length == b.length && a.indexed.every((entry) => entry.$2 == b[entry.$1]);

/// 스트림 전달은 비동기이므로 조건이 맞을 때까지 최대 2초 기다린다.
Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
